            // In other systems the normal arrival code builds the markers later.
            else if (target == here && view == 3 && site.ObjectActor != None && site.ScanEmitter == None)
            {
                site.SpawnSystemScanMarker(false);
            }
