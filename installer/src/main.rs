//! The installer as one program, step by step in place of deploy.sh. So far only
//! `--check`: what would a deploy change? It prints the same as `./deploy.sh <profile> --check`.
mod disk;
mod lua;
mod plugins;
mod profile;
mod vendor;

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

type Result<T> = std::result::Result<T, String>;

/// The folder of koreader-kit: KK_REPO, or the current folder or one above it.
fn repo() -> Result<PathBuf> {
    if let Some(dir) = std::env::var_os("KK_REPO") {
        return Ok(dir.into());
    }
    let here = std::env::current_dir().map_err(|e| e.to_string())?;
    here.ancestors()
        .find(|d| d.join("profiles").is_dir() && d.join("tools/apply.lua").is_file())
        .map(Path::to_path_buf)
        .ok_or_else(|| "Run this in the koreader-kit folder, or set KK_REPO.".into())
}

fn check(repo: &Path, name: &str) -> Result<()> {
    let profile = profile::Profile::load(repo, name)?;
    let root = disk::root(&profile)?;
    println!("{name}: {}", root.display());

    let dir = profile.dir.to_str().ok_or("The folder name is not UTF-8.")?;
    let apply = repo.join("tools/apply.lua");
    vendor::fetch(repo, &profile.dir.join("vendor.lock"))?;
    let setups = lua::run(&apply, &[dir, "--setups"])?;
    let uses: BTreeSet<&str> = setups.lines().filter_map(|l| l.split_once(' ')).map(|(_, u)| u).collect();
    for setup in uses {
        let lock = repo.join("setups").join(setup).join("vendor.lock");
        if lock.is_file() {
            vendor::fetch(repo, &lock)?;
        }
    }

    for p in plugins::plan(repo, &profile, &root)? {
        println!("plugin {} ({}): {}", p.id, p.owner, p.act);
    }
    let root = root.to_str().ok_or("The path of the reader is not UTF-8.")?;
    let (changes, _) = lua::run_code(&apply, &[dir, root, "--check"])?; // code 1: there are changes
    print!("{changes}");
    Ok(())
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [name, flag] = args.as_slice() else { return usage() };
    if flag != "--check" {
        return usage();
    }
    match repo().and_then(|r| check(&r, name)) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("{e}");
            ExitCode::FAILURE
        }
    }
}

fn usage() -> ExitCode {
    eprintln!("usage: koreader-kit <profile> --check   (to install, use ./deploy.sh <profile>)");
    ExitCode::from(2)
}
