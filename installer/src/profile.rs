//! The KK_* values of a profile: platforms/<name>/platform.sh, then profiles/<name>/profile.sh.
//! Only plain lines like KK_LABEL=Kindle are read; the shell functions stay with deploy.sh.
use crate::Result;
use std::collections::HashMap;
use std::path::{Path, PathBuf};

pub struct Profile {
    pub name: String,
    pub dir: PathBuf,
    vars: HashMap<String, String>,
}

fn read(path: &Path) -> Result<String> {
    std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))
}

fn parse(text: &str, vars: &mut HashMap<String, String>) -> Result<()> {
    for line in text.lines().filter(|l| l.starts_with("KK_")) {
        let Some((key, rest)) = line.split_once('=') else { continue };
        let value = match rest.strip_prefix('"') {
            Some(quoted) => quoted.split('"').next().unwrap_or(""),
            None => rest.split(char::is_whitespace).next().unwrap_or(""),
        };
        if value.contains(['$', '`', '\'', '\\']) {
            return Err(format!("Only plain values can be read, not: {line}"));
        }
        vars.insert(key.into(), value.into());
    }
    Ok(())
}

impl Profile {
    pub fn load(repo: &Path, name: &str) -> Result<Self> {
        let dir = repo.join("profiles").join(name);
        let text = read(&dir.join("profile.sh")).map_err(|_| format!("There is no profile {name}."))?;
        let platform = text
            .lines()
            .find_map(|l| l.strip_prefix(". \"$REPO/")?.strip_suffix('"'))
            .ok_or_else(|| format!("profiles/{name}/profile.sh names no platform."))?;
        let mut vars = HashMap::new();
        parse(&read(&repo.join(platform))?, &mut vars)?;
        parse(&text, &mut vars)?;
        Ok(Self {
            name: name.into(),
            dir,
            vars,
        })
    }

    /// A value, or "" when it is not set.
    pub fn var(&self, key: &str) -> &str {
        self.vars.get(key).map_or("", String::as_str)
    }

    /// The folder a reader must have: a profile that installs KOReader names another one.
    pub fn required_dir(&self) -> &str {
        match self.var("KK_REQUIRE_DIR") {
            "" => self.var("KK_KO_DIR"),
            dir => dir,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_plain_values_and_leaves_functions_alone() {
        let mut vars = HashMap::new();
        parse(
            "# KK_A=no\nKK_A=.adds/koreader   # note\nKK_B=\"one two\"  # note\nKK_C=   # empty\nkk_install() {\n    KK_D=x\n}\n",
            &mut vars,
        )
        .unwrap();
        assert_eq!(vars["KK_A"], ".adds/koreader");
        assert_eq!(vars["KK_B"], "one two");
        assert_eq!(vars["KK_C"], "");
        assert_eq!(vars.len(), 3);
    }

    #[test]
    fn refuses_a_value_that_needs_a_shell() {
        assert!(parse("KK_A=$HOME/x\n", &mut HashMap::new()).is_err());
    }

    #[test]
    fn every_profile_loads() {
        let repo = Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap();
        for entry in std::fs::read_dir(repo.join("profiles")).unwrap() {
            let name = entry.unwrap().file_name().into_string().unwrap();
            let p = Profile::load(repo, &name).unwrap();
            assert!(!p.var("KK_KO_DIR").is_empty() && !p.required_dir().is_empty(), "{name}");
        }
    }
}
