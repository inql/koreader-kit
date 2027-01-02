//! Runs the Lua tools of tools/ in the built-in LuaJIT, so settings have one set of rules.
use crate::Result;
use mlua::{Lua, MultiValue};
use std::path::Path;
use std::sync::{Arc, Mutex};

#[derive(Default)]
struct State {
    out: String,
    exit: Option<i64>,
}

/// Runs `luajit <script> <args>` and returns what it prints. An exit code other than 0 is an error.
pub fn run(script: &Path, args: &[&str]) -> Result<String> {
    match run_code(script, args)? {
        (out, 0) => Ok(out),
        (_, code) => Err(format!("{} ended with code {code}", script.display())),
    }
}

/// The same, for a script whose exit code is an answer.
pub fn run_code(script: &Path, args: &[&str]) -> Result<(String, i64)> {
    let name = script.to_str().ok_or("The folder name is not UTF-8.")?.replace('\\', "/");
    let source = std::fs::read_to_string(script).map_err(|e| format!("{name}: {e}"))?;
    let state = Arc::new(Mutex::new(State::default()));
    let ended = start(&name, &source, args, &state);
    let mut state = state.lock().map_err(|e| e.to_string())?;
    match (ended, state.exit) {
        (Err(e), None) => Err(format!("{name}: {e}")),
        (_, code) => Ok((std::mem::take(&mut state.out), code.unwrap_or(0))),
    }
}

fn start(name: &str, source: &str, args: &[&str], state: &Arc<Mutex<State>>) -> mlua::Result<()> {
    // SAFETY: only for the scripts of this repo; they need LuaJIT's whole standard library.
    let lua = unsafe { Lua::unsafe_new() };
    let globals = lua.globals();
    let arg = lua.create_sequence_from(args.iter().copied())?;
    arg.raw_set(0, name)?;
    globals.set("arg", arg)?;
    let printed = state.clone();
    globals.set(
        "print",
        lua.create_function(move |lua, values: MultiValue| {
            let tostring: mlua::Function = lua.globals().get("tostring")?;
            let words = values
                .into_iter()
                .map(|v| tostring.call::<String>(v))
                .collect::<mlua::Result<Vec<_>>>()?;
            let mut state = printed.lock().map_err(mlua::Error::runtime)?;
            state.out += &words.join("\t");
            state.out.push('\n');
            Ok(())
        })?,
    )?;
    // os.exit would end this program too, so it ends the script with an error instead.
    let exited = state.clone();
    globals.get::<mlua::Table>("os")?.set(
        "exit",
        lua.create_function(move |_, code: Option<i64>| -> mlua::Result<()> {
            exited.lock().map_err(mlua::Error::runtime)?.exit = Some(code.unwrap_or(0));
            Err(mlua::Error::runtime("exit"))
        })?,
    )?;
    lua.load(source).set_name(format!("@{name}")).exec()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lua(source: &str) -> Result<(String, i64)> {
        let file = std::env::temp_dir().join(format!("kk-{}-{}.lua", std::process::id(), source.len()));
        std::fs::write(&file, source).unwrap();
        let out = run_code(&file, &["a", "b"]);
        std::fs::remove_file(&file).unwrap();
        out
    }

    #[test]
    fn returns_what_the_script_prints() {
        assert_eq!(
            lua("print(arg[1], arg[2], #arg, nil) print(jit ~= nil)").unwrap(),
            ("a\tb\t2\tnil\ntrue\n".into(), 0)
        );
    }

    #[test]
    fn exit_ends_only_the_script() {
        assert_eq!(lua("print(1) os.exit(0) print(2)").unwrap(), ("1\n".into(), 0));
        assert_eq!(lua("print(1) os.exit(3)").unwrap(), ("1\n".into(), 3));
        assert!(lua("error('broken')").unwrap_err().contains("broken"));
    }
}
