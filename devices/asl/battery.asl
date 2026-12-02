DefinitionBlock ("", "DSDT", 2, "WINVIR", "BATTERY ", 1)
{
    External (\_SB.PWRB, DeviceObj)
    Scope (\_SB)
    {
        OperationRegion (BREG, SystemMemory, 0x09090000, 0x18)
        Field (BREG, DWordAcc, NoLock, Preserve)
        {
            BPRS, 32,
            BAC_, 32,
            BSTA, 32,
            BREM, 32,
            BRAT, 32,
            BVLT, 32
        }
        Device (ADP1)
        {
            Name (_HID, "ACPI0003")
            Method (_PSR, 0, NotSerialized) { Return (BAC_) }
            Method (_STA, 0, NotSerialized) { Return (0x0F) }
            Name (_PCL, Package (1) { \_SB })
        }
        Device (BAT0)
        {
            Name (_HID, EisaId ("PNP0C0A"))
            Name (_UID, 0)
            Name (_PCL, Package (1) { \_SB })
            Method (_STA, 0, NotSerialized)
            {
                If (BPRS) { Return (0x1F) }
                Return (0x0F)
            }
            Method (_BIF, 0, NotSerialized)
            {
                Return (Package (13)
                {
                    1, 100000, 100000, 1, 11400, 10000, 5000, 1000, 1000,
                    "Battery", "0001", "Li-ion", "Paralleli"
                })
            }
            Method (_BST, 0, NotSerialized)
            {
                Return (Package (4) { BSTA, BRAT, BREM, BVLT })
            }
        }
    }
}
