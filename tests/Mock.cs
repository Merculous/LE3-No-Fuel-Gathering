// Synthetic LE3 objects for running the packaged functions without the game.
// The test driver translates syntax and inserts the two functions at the markers.
namespace NFG_@MODE@ {
using System;
using System.Collections.Generic;

public class SFXGalaxyMapObject {
    public bool visible = true, usable = true;
    public int visits;
    public bool IsVisible() => visible;
    public bool IsUsable() => usable;
    public virtual void ObjectVisited() { ++visits; }
}

public class SFXSystemLevelObject : SFXGalaxyMapObject {
    public bool scanned, visited, destroyed = true;
    public object ScanEmitter, ObjectActor = new object();
    public bool HasBeenSystemScanned() => scanned;
    public bool CanBeSystemScanned() => destroyed && !visited && usable;
    public void SpawnSystemScanMarker(bool sound) {
        if (sound) throw new Exception("Unexpected scan sound");
        ScanEmitter = new object();
    }
}

public class BioPlanet : SFXSystemLevelObject {
    public const string BaseWreck = "SFXGalaxyMapDestroyedFuelDepot";
    public const string Dynamic = "SFXGalaxyMapFuelDepotDestroyable";
    public class TypeInfo { public string Name = BaseWreck; }
    public TypeInfo Class = new TypeInfo();
    public int writes;
    public bool IsVisited() => visited;
    public void SetVisited(bool value) { visited = value; ++writes; }
    public void SetSystemScannedState(bool value) { scanned = value; ++writes; }
    public void RemoveSystemScanMarker() { ScanEmitter = null; }
}

public class SFXCluster : SFXGalaxyMapObject {
    public List<SFXSystem> Systems = new List<SFXSystem> { null };
}
public class SFXSystem : SFXGalaxyMapObject {
    public SFXCluster Outer;
    public List<BioPlanet> Planets = new List<BioPlanet> { null };
    public List<SFXGalaxyMapObject> Children = new List<SFXGalaxyMapObject> { null, new SFXGalaxyMapObject() };
    public bool m_bSystemReapersActive = true;
    public int m_nScannedPlanets;
    public float m_fReaperAlertLevel = 0.25f;
    public BioCameraBehaviorGalaxy cam;
    public BioCameraBehaviorGalaxy GetGalaxyBehavior() => cam;
    public SFXSystem(SFXCluster cluster, BioCameraBehaviorGalaxy camera) {
        Outer = cluster;
        cluster.Systems.Add(this);
        cam = camera;
    }
    public BioPlanet Add(string name = BioPlanet.BaseWreck) {
        var p = new BioPlanet();
        p.Class.Name = name;
        Planets.Add(p);
        Children.Add(p);
        return p;
    }
    // @arrival
}

public class BioWorldInfo {
    public static BioWorldInfo Current;
    public int choice, welcomeWrites;
    public bool welcomed;
    public bool GetBool(int id) => id == 54875 ? welcomed : throw new Exception("Wrong welcome flag");
    public void SetBool(int id, bool value, bool achievements, bool skip) {
        if (id != 54875 || !value || achievements || !skip) throw new Exception("Unexpected plot write");
        welcomed = true;
        ++welcomeWrites;
    }
    public void SetInt(int id, int value, bool skip) {
        if (id != 54874 || !skip) throw new Exception("Wrong option write");
        choice = value;
    }
    public BioPlayerController player = new BioPlayerController();
    public BioWorldInfo GetGlobalVariables() => this;
    public int GetInt(int id) => id == 54874 ? choice : throw new Exception("Wrong plot int");
    public BioPlayerController GetLocalPlayerController() => player;
}
public class BioPlayerController {
    public BioPlayerController HintSystem => this;
    public List<string> messages = new List<string>();
    public void AddNotification_Custom(double time, string title, string counts, params object[] args) {
        if (time == 12 && title != "No Fuel Gathering")
            throw new Exception("The welcome title must identify the mod");
        messages.Add(time == 12 ? title + " " + counts + " " + args[0] : counts);
    }
}
public class BioCameraBehaviorGalaxy {
    public BioSFHandler_GalaxyMap ui;
    public BioSFHandler_GalaxyMap GetGUI() => ui;
    public int m_nCurrentState = 3, Location = 1, m_vLastCameraLocation, titleUpdates, fuelUpdates;
    public bool m_bPaused = true, m_bRefreshPlanetUsable, m_bRebuildPlanetRingCache;
    public BioCameraBehaviorGalaxy m_pCameraObject => this;
    public BioCameraBehaviorGalaxy m_pGalaxyMap => this;
    public List<SFXCluster> Clusters = new List<SFXCluster> { null };
    public SFXSystem m_pCurrentSystem;
    public void UpdateFuelAndCashDisplay() { ++fuelUpdates; }
    public void UpdateUITitle() { ++titleUpdates; }
    public void BuildSelectors() {}
    public void UpdateSelectorPositions() {}
}
public class BioSFHandler_GalaxyMap {
    public bool m_bInitialized, bForceControlUpdate;
    public int TextGalaxyTitle;
    public float alertValue;
    public BioCameraBehaviorGalaxy oGalaxyCam;
    public void AS_SetReaperAlert(float value) { alertValue = value; }
    public void AS_UpdateFuelRemaining(string a, string b) {}
    public void SetTitleStrings(int title, int percent) {}
    // @open
}

// Common surface of the pause menu passed to the real option scripts.
public class BioSFHandler_Options {
    public int GuiMode;
    public struct OptionText { public int Label, Story, Value; }
    public class TextSliderOption {
        public List<OptionText> Values = new List<OptionText>();
        public int Story = 50, DefaultVal;
    }
}
public class SliderBase {
    public BioSFHandler_Options Outer = new BioSFHandler_Options();
    protected int Clamp(int value, int min, int max) => Math.Clamp(value, min, max);
}

// @sliders

public static class Cases {
    static void Check(bool ok, string message) {
        if (!ok) throw new Exception("@MODE@ " + message);
    }

    public static void Run() {
        string mode = "@MODE@";
        bool all = mode == "Galaxy", system = mode == "System", travel = mode == "Travel";
        bool reveal = mode == "Reveal", manual = mode == "Manual" || reveal;
        var world = BioWorldInfo.Current = new BioWorldInfo();
        // @sliderTests
        var messages = world.player.messages;
        var cam = new BioCameraBehaviorGalaxy();
        var ui = cam.ui = new BioSFHandler_GalaxyMap { oGalaxyCam = cam };
        var home = new SFXCluster();
        var distant = new SFXCluster();
        var locked = new SFXCluster { usable = false };
        cam.Clusters.AddRange(new[] { home, distant, locked });
        var start = cam.m_pCurrentSystem = new SFXSystem(home, cam);
        var next = new SFXSystem(home, cam);
        var empty = new SFXSystem(home, cam);
        var hidden = new SFXSystem(home, cam) { visible = false };
        var wreck = start.Add();
        var spent = start.Add();
        spent.scanned = spent.visited = true;
        var marked = next.Add(BioPlanet.Dynamic);
        marked.scanned = true;
        var other = new SFXSystem(distant, cam).Add();
        var station = start.Add(BioPlanet.Dynamic);
        station.destroyed = false;
        var asset = start.Add("BioPlanet");
        asset.scanned = true;
        var unknown = start.Add("SFXGalaxyMapDestroyedFuelDepotExtra");
        var invisible = start.Add();
        invisible.visible = false;
        var blocked = next.Add();
        blocked.usable = false;
        var secret = hidden.Add();
        var future = new SFXSystem(locked, cam).Add();
        var excluded = new[] { spent, station, asset, unknown, invisible, blocked, secret, future };

        // Native initialization can visit the initial system before the UI is ready.
        start.ObjectVisited();
        ui.Initialize();
        Check(wreck.visited == (all || system), "starting system");
        Check(wreck.scanned == (all || system || reveal), "scan state");
        Check(other.visited == all && other.scanned == (all || reveal), "remote system");
        Check(marked.visited == all, "already scanned is still uncollected");
        Check(ui.m_bInitialized && !cam.m_bPaused && cam.titleUpdates == 1 && cam.fuelUpdates == 1 &&
              ui.alertValue == 0.25f && start.visits == 1 && !start.m_bSystemReapersActive, "map UI");
        Check(asset.ScanEmitter != null && (wreck.ScanEmitter != null) == reveal, "markers");
        bool active = mode != "Restore";
        Check(messages.Count == (active ? 1 : 0) && world.welcomeWrites == messages.Count, "welcomed once");
        if (active) {
            string expected = "No Fuel Gathering Thanks for installing, Commander! Found 3/4 fuel resources to gather. ";
            if (all) expected += "Gathered 3 for you!";
            else if (system) expected += "Gathered 1 in this system for you!";
            else if (travel) expected += "I will gather them when you travel!";
            else if (reveal) expected += "Revealed 2 new markers for manual pickup!";
            else expected += "Scan and pick them up yourself!";
            expected += " Have fun exploring!";
            if (manual) expected += "    System 1/2    Cluster 2/3";
            Check(messages[0] == expected, "first message: " + messages[0]);
        }
        messages.Clear();
        int writes = wreck.writes + marked.writes + other.writes;
        ui.Initialize();
        Check(messages.Count == (manual ? 1 : 0) && world.welcomeWrites == (active ? 1 : 0), "never repeat welcome");
        Check(writes == wreck.writes + marked.writes + other.writes, "idempotent reopen");
        foreach (var obj in excluded) Check(obj.writes == 0, "non-target changed on open");

        messages.Clear();
        ui.Initialize();
        Check(messages.Count == (manual ? 1 : 0), "map-open notification");
        if (manual) Check(messages[0] == "System 1/2    Cluster 2/3", "initial counts");
        messages.Clear();
        var dynamic = new SFXSystem(distant, cam).Add();
        next.ObjectVisited();
        Check(marked.visited == (travel || system || all), "arrival");
        Check(dynamic.writes == 0, "arrival revisited a remote system");
        Check(messages.Count == (manual || travel || system ? 1 : 0), "arrival notification");
        if (travel || system) Check(messages[0] == "Fuel wrecks marked as gathered: 1", "destination count");
        if (manual) Check(messages[0] == "System 1/1    Cluster 2/3", "destination counts");
        messages.Clear();
        empty.ObjectVisited();
        if (manual) Check(messages.Count == 1 && messages[0] == "System 0/0    Cluster 2/3", "empty system");
        messages.Clear();
        start.ObjectVisited();
        Check(wreck.visited == (all || system || travel), "return trip");
        foreach (var obj in excluded) Check(obj.writes == 0, "non-target changed on arrival");
        messages.Clear();
        marked.visited = wreck.visited = true;
        next.ObjectVisited();
        Check(messages.Count == 0, "depleted cluster must stay quiet");
        locked.usable = true;
        station.destroyed = true;
        messages.Clear();
        ui.Initialize();
        Check(future.scanned == (all || reveal) && dynamic.scanned == (all || reveal), "dynamic unlock");
        Check(future.visited == all && dynamic.visited == all, "check newly unlocked systems on each map open");
        Check(world.welcomeWrites == (active ? 1 : 0), "unlock never repeats welcome");
        if (all || system) Check(messages.Count == 1 && messages[0] == "Fuel wrecks marked as gathered: " + (all ? 3 : 1), "new wreck count");
        messages.Clear();
        ui.Initialize();
        if (!manual) Check(messages.Count == 0, "zero count stays silent");
        Check(station.visited == (all || system) && station.scanned == (all || system || reveal), "destroyed station");
        world.choice = 10; // Keep the installer mode but silence its hints.
        messages.Clear();
        ui.Initialize();
        start.ObjectVisited();
        Check(messages.Count == 0, "hints disabled");
        Check(station.visited == (all || system || travel), "recheck on return");

        // The per-save integer can override every installer default except Restore.
        foreach (int option in new[] { 1, 2, 3, 4, 5, 11, 12, 13, 14, 15, 0 }) {
            world.choice = option;
            var fresh = start.Add();
            var remote = new SFXSystem(distant, cam).Add();
            messages.Clear();
            ui.Initialize();
            bool enabled = mode != "Restore";
            int selectedMode = option % 10;
            bool galaxy = enabled && (selectedMode == 1 || (option == 0 && all));
            bool pickup = galaxy || enabled && (selectedMode == 3 || (option == 0 && system));
            bool markers = enabled && (option == 4 || option == 14 || (option == 0 && reveal));
            bool notification = enabled && (option == 4 || option == 5 || (option == 0 && manual));
            Check(fresh.visited == pickup && remote.visited == galaxy, "override scope " + option);
            Check(fresh.scanned == (markers || pickup) && remote.scanned == (markers || galaxy), "override reveal " + option);
            Check(messages.Count == (notification || (pickup && option < 10) ? 1 : 0), "override notices " + option);
            messages.Clear();
            start.ObjectVisited();
            if (option >= 10) Check(messages.Count == 0, "muted arrival " + option);
            Check(world.welcomeWrites == (active ? 1 : 0), "mode change repeated welcome");
            Check(fresh.visited == (pickup || enabled && (selectedMode == 2 || option == 0 && travel)), "override arrival " + option);
        }
        var second = BioWorldInfo.Current = new BioWorldInfo { choice = 15 };
        ui.Initialize();
        Check(second.welcomeWrites == (active ? 1 : 0), "independent welcome on second save");
        if (active) Check(!second.player.messages[0].Contains("Cluster"), "muted hints on first open");
        BioWorldInfo.Current = world;
        ui.Initialize();
        Check(world.welcomeWrites == (active ? 1 : 0), "return to first save");
    }
}
}
