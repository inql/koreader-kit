//! Finds the reader: KK_ROOT, or the USB disk with the label of the platform.
use crate::profile::Profile;
use crate::Result;
use std::path::PathBuf;
#[cfg(target_os = "linux")]
use std::process::Command;

pub fn root(profile: &Profile) -> Result<PathBuf> {
    let root = match std::env::var_os("KK_ROOT").filter(|r| !r.is_empty()) {
        Some(dir) => PathBuf::from(dir),
        None => match profile.var("KK_LABEL") {
            "" => {
                return Err(format!(
                    "The USB label of {} is not known. Mount the reader and set KK_ROOT=<its folder>.",
                    profile.name
                ))
            }
            label => by_label(label)?,
        },
    };
    let needed = profile.required_dir();
    if !root.join(needed).is_dir() {
        return Err(format!("{} has no {needed}/ folder.", root.display()));
    }
    Ok(root)
}

#[cfg(target_os = "linux")]
fn output(program: &str, args: &[&str]) -> Result<String> {
    let out = Command::new(program)
        .args(args)
        .output()
        .map_err(|e| format!("{program}: {e}"))?;
    if !out.status.success() {
        return Err(format!("{program}: {}", String::from_utf8_lossy(&out.stderr).trim()));
    }
    Ok(String::from_utf8_lossy(&out.stdout).trim().to_string())
}

#[cfg(target_os = "linux")]
fn by_label(label: &str) -> Result<PathBuf> {
    let disks = output("lsblk", &["-prno", "NAME,LABEL"])?;
    let device = disks
        .lines()
        .filter_map(|l| l.split_once(' '))
        .find(|(_, l)| l.trim() == label)
        .map(|(name, _)| name)
        .ok_or_else(|| format!("No {label} disk found. Plug the reader in over USB."))?;
    let mount = || output("lsblk", &["-no", "MOUNTPOINT", device]);
    let mut folder = mount()?;
    if folder.is_empty() {
        output("udisksctl", &["mount", "-b", device])?;
        folder = mount()?;
    }
    Ok(folder.into())
}

#[cfg(target_os = "macos")]
fn by_label(label: &str) -> Result<PathBuf> {
    let folder = PathBuf::from("/Volumes").join(label);
    if folder.is_dir() {
        Ok(folder)
    } else {
        Err(format!("No {label} disk found. Plug the reader in over USB."))
    }
}

#[cfg(not(any(target_os = "linux", target_os = "macos")))]
fn by_label(label: &str) -> Result<PathBuf> {
    Err(format!(
        "Plug the reader in over USB and set KK_ROOT to its drive, the one named {label}."
    ))
}
