DefinitionBlock ("", "DSDT", 2, "WINVIR", "GEDEVT  ", 1)
{
    External (\_SB.PWRB, DeviceObj)
    External (\_SB.BAT0, DeviceObj)
    External (\_SB.ADP1, DeviceObj)
    Scope (\_SB)
    {
        Device (GED_)
        {
            Name (_HID, "ACPI0013")
            OperationRegion (EREG, SystemMemory, 0x09080000, 0x04)
            Field (EREG, DWordAcc, NoLock, WriteAsZeros)
            {
                ESEL, 32
            }
            Method (_EVT, 1, Serialized)
            {
                Local0 = ESEL
                If ((Local0 & 2) == 2)
                {
                    Notify (PWRB, 0x80)
                }
                If ((Local0 & 4) == 4)
                {
                    Notify (BAT0, 0x80)
                    Notify (BAT0, 0x81)
                    Notify (ADP1, 0x80)
                }
            }
        }
    }
}
