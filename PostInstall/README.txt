================================================================
  CHAMBERTECH - POST-INSTALL TOOLS
================================================================

Start with the ChamberTech Hub: the icon on the desktop, or
Start menu > ChamberTech > ChamberTech Hub. It shows what was
changed on this PC, the drivers left to install, the result of
the last check, and how to undo any of it.

ORDER OF OPERATIONS (same as the Hub)
  1. Chipset driver FIRST, then restart
  2. Graphics driver (Drivers\NVIDIA or Drivers\AMD)
  3. Network driver, only if internet is missing or slow
  4. (Optional) Tools - DDU if you're coming from an old install

START MENU > CHAMBERTECH
  ChamberTech Hub     the page described above
  Check my PC         read-only check of every setting, then
                      opens the Hub with the results
  ChamberTech Tools   START-HERE.bat, the menu below

START-HERE.bat asks Windows for administrator permission itself.
    [1] Check my PC
    [2] Check + save a ChamberReport zip on the Desktop
    [5] Preview undo    [6] Undo the setup
  Setup record: C:\ChamberTech\deployment-receipt.json
================================================================
