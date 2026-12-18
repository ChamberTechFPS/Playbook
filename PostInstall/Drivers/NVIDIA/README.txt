NVIDIA GPU DRIVERS
------------------
Drop your driver installer in this folder, or download:

  Official:     https://www.nvidia.com/drivers
  App-free:     https://www.techpowerup.com/nvcleanstall/
                (NVCleanstall - strips telemetry and bloat from
                 the driver package; recommended for comp rigs)

Chamber tips:
  - Custom install > uncheck GeForce Experience / NVIDIA App
    unless you need ShadowPlay
  - All imports change the global Base Profile. In NVIDIA Profile
    Inspector, export your existing profiles before running an import.
    Keep the backup outside the Chamber installation folder.
  - Import only what you want. 3D leaves sync and DLSS alone.
    GSYNC+VSYNC changes synchronization. DLSS changes two SR overrides.
  - To revert, import your saved profiles in Profile Inspector. Check
    each changed setting against your baseline, especially settings
    absent from the backup. Windows Restore in Chamber does not undo
    manual driver changes.
