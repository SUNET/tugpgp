## [0.5.0] - 2026-12-23

### Added

- Native accessibility support across all views (#51).
- GitHub Actions CI workflows for Linux packages (Fedora 45/44, AlmaLinux 10,
  Debian 13/sid, Ubuntu 25.10/26.04) and Windows x86_64/aarch64 builds.
- Fedora x86_64 signing and NSIS installer build scripts for Windows x64 and arm64 releases.
- Updated `wecanencrypt` (0.19.1), Tauri, and frontend dependencies (#50).

### Fixed

- DatePicker focus/bounds and key path handling.

## [0.1.3] - 2025-01-09

### Added

- Allow creating duplicate keys #17.
- Saves ssh public key too #15.
- Upgraded jce dependency to 0.15.0.

## [0.1.2] - 2023-03-2

- Upgraded jce dependency to 0.13.1.



## [0.1.1] - 2023-01-24

- Upgraded jce dependency to 0.13.0.


## [0.1.0] - 2023-01-19

### Fixed

- Fixed typo in the save_key function #12.



## [0.0.5] - 2023-01-18

### Fixed

- Suppresses OTP disable error for Yubikey 4 #11.


## [0.0.4] - 2023-01-16

### Fixed

- UIDs are now properly set in the key #7.

## [0.0.3] - 2022-12-05

### Added

- Adds `--allow-secret` flag to allow saving private key #5.
- Double check before erasing Yubikey #4
- Text can be seen even in dark mode #3.
