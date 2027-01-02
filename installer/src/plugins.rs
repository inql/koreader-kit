//! What a deploy would do with each plugin, by the stamps it leaves in the plugin folders.
use crate::profile::Profile;
use crate::{lua, vendor, Result};
use std::path::{Path, PathBuf};

pub struct Planned {
    pub id: String,
    pub owner: String,
    pub act: &'static str,
}

/// The files of one of our own plugins that go to the device, as "./path": no tests.
fn own_files(dir: &Path, prefix: &str, out: &mut Vec<String>) -> std::io::Result<()> {
    for entry in std::fs::read_dir(dir)? {
        let entry = entry?;
        let name = entry.file_name().to_string_lossy().into_owned();
        let path = format!("{prefix}/{name}");
        if entry.file_type()?.is_dir() {
            if path != "./tests" {
                own_files(&entry.path(), &path, out)?;
            }
        } else if name != "vendor.lock" {
            out.push(path);
        }
    }
    Ok(())
}

/// The same stamp as in deploy.sh: the hash of the lines `sha256sum` prints for the files.
fn own_hash(dir: &Path) -> Result<String> {
    let mut files = Vec::new();
    own_files(dir, ".", &mut files).map_err(|e| format!("{}: {e}", dir.display()))?;
    files.sort();
    let mut lines = String::new();
    for f in files {
        lines += &format!("{}  {f}\n", vendor::sha256_file(&dir.join(&f))?);
    }
    vendor::sha256(lines.as_bytes()).map_err(|e| e.to_string())
}

/// pinned: reinstall when the pinned zip changed. device: install only when missing.
/// own: a plugin from this repo, reinstall when it changed.
fn act(installed: &Path, owner: &str, picked: bool, hash: impl FnOnce() -> Result<String>) -> Result<&'static str> {
    let there = installed.is_dir();
    if !picked {
        return Ok(if there { "disable" } else { "skip" });
    }
    if !there {
        return Ok("install");
    }
    if owner == "device" {
        return Ok("keep");
    }
    let stamp = std::fs::read_to_string(installed.join(".kk-sha256")).unwrap_or_default();
    Ok(if stamp.trim_end() == hash()? { "keep" } else { "update" })
}

pub fn plan(repo: &Path, profile: &Profile, root: &Path) -> Result<Vec<Planned>> {
    let folder = |id: &str| -> PathBuf {
        root.join(profile.var("KK_KO_DIR"))
            .join("plugins")
            .join(format!("{id}.koplugin"))
    };
    let mut out = Vec::new();
    for id in profile.var("KK_OWN_PLUGINS").split_whitespace() {
        let source = repo.join("plugins").join(format!("{id}.koplugin"));
        out.push(Planned {
            id: id.into(),
            owner: "own".into(),
            act: act(&folder(id), "own", true, || own_hash(&source))?,
        });
    }
    let lines = if profile.dir.join("plugins.lua").is_file() {
        let dir = profile.dir.to_str().ok_or("The folder name is not UTF-8.")?;
        lua::run(&repo.join("tools/plugins.lua"), &[dir, "plan"])?
    } else {
        profile
            .var("KK_PLUGINS")
            .split_whitespace()
            .map(|p| format!("{p} {p}.koplugin.zip pinned yes\n"))
            .collect()
    };
    for line in lines.lines() {
        let [id, zip, owner, picked] = line.split_whitespace().collect::<Vec<_>>()[..] else {
            return Err(format!("Unknown line in the plugin plan: {line}"));
        };
        let act = act(&folder(id), owner, picked == "yes", || {
            vendor::sha256_file(&repo.join(".cache").join(zip))
        })?;
        out.push(Planned {
            id: id.into(),
            owner: owner.into(),
            act,
        });
    }
    Ok(out)
}
