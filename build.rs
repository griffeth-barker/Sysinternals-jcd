use std::fs;
use std::path::Path;

fn main() {
    let out_dir = std::env::var("OUT_DIR").unwrap();
    let target_dir = Path::new(&out_dir).parent().unwrap().parent().unwrap().parent().unwrap();

    let (src, dst_name) = if cfg!(windows) {
        ("src/jcd_profile.ps1", "jcd_profile.ps1")
    } else {
        ("src/jcd_function.sh", "jcd_function.sh")
    };

    let dst = target_dir.join(dst_name);

    if let Err(e) = fs::copy(src, &dst) {
        println!("cargo:warning=Failed to copy {}: {}", src, e);
    } else {
        println!("cargo:warning=Copied {} to {}", src, dst.display());
    }

    println!("cargo:rerun-if-changed={}", src);
}
