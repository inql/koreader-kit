//! Pinned downloads: vendor.lock names a file, its address and its hash; files live in .cache/.
use crate::Result;
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io;
use std::path::Path;

pub fn sha256(mut from: impl io::Read) -> io::Result<String> {
    let mut hash = Sha256::new();
    io::copy(&mut from, &mut hash)?;
    Ok(hash.finalize().iter().map(|b| format!("{b:02x}")).collect())
}

pub fn sha256_file(path: &Path) -> Result<String> {
    File::open(path)
        .and_then(sha256)
        .map_err(|e| format!("{}: {e}", path.display()))
}

/// Downloads the files of a vendor.lock that are missing or have another hash.
pub fn fetch(repo: &Path, lock: &Path) -> Result<()> {
    let text = std::fs::read_to_string(lock).map_err(|e| format!("{}: {e}", lock.display()))?;
    let cache = repo.join(".cache");
    std::fs::create_dir_all(&cache).map_err(|e| e.to_string())?;
    for line in text.lines().filter(|l| !l.starts_with('#') && !l.trim().is_empty()) {
        let [name, url, sha] = line.split_whitespace().collect::<Vec<_>>()[..] else {
            return Err(format!("{}: not \"name url sha256\": {line}", lock.display()));
        };
        let file = cache.join(name);
        if file.is_file() && sha256_file(&file)? == sha {
            continue;
        }
        eprintln!("fetch {name}");
        let part = cache.join(format!("{name}.part"));
        let mut body = ureq::get(url)
            .call()
            .map_err(|e| format!("{name}: {e}"))?
            .into_body()
            .into_reader();
        File::create(&part)
            .and_then(|mut f| io::copy(&mut body, &mut f))
            .map_err(|e| format!("{name}: {e}"))?;
        if sha256_file(&part)? != sha {
            return Err(format!("hash mismatch: {name}"));
        }
        std::fs::rename(&part, &file).map_err(|e| format!("{name}: {e}"))?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    #[test]
    fn hashes_like_sha256sum() {
        assert_eq!(
            super::sha256(&b"abc"[..]).unwrap(),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }
}
