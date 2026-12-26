pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// Cosmetic preferences only. No account data, prompt state or secrets.
Singleton {
    id: root
    readonly property var defaults: ({
        showSeconds:false, dateStyle:"long", clockFormat:"system", showProfile:true,
        showMedia:true, showTrack:false, showWeather:true, showResources:true, showSystem:true,
        notifications:"count"
    })
    readonly property var choices: ({dateStyle:["long","short","hidden"], clockFormat:["system","12","24"], notifications:["hidden","count","full"]})
    property var prefs: defaults
    readonly property bool showSeconds: prefs.showSeconds
    readonly property string dateStyle: prefs.dateStyle
    readonly property string clockFormat: prefs.clockFormat
    readonly property bool showProfile: prefs.showProfile
    readonly property bool showMedia: prefs.showMedia
    readonly property bool showTrack: prefs.showTrack
    readonly property bool showWeather: prefs.showWeather
    readonly property bool showResources: prefs.showResources
    readonly property bool showSystem: prefs.showSystem
    readonly property string notifications: prefs.notifications
    property bool writable: false
    property string issue
    property bool saving: false
    property bool pending: false
    function valid(k,v) {
        return Object.keys(defaults).includes(k) && typeof v === typeof defaults[k] &&
            (!choices[k] || choices[k].includes(v));
    }
    function set(k,v) {
        if (!writable || !valid(k,v) || prefs[k]===v) return;
        const next=Object.assign({},prefs);
        next[k]=v;
        prefs=next;
        save();
    }
    function save() {
        if (saving) { pending=true; return; }
        saving=true;
        storage.setText(JSON.stringify(prefs,null,2)+"\n");
    }
    FileView {
        id: storage
        path: Paths.config + "/lock-style.json"
        atomicWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: if (!root.saving) reload()
        onLoaded: {
            if (root.saving) return;
            try {
                const data=JSON.parse(text());
                if (!data || typeof data!=="object" || Array.isArray(data)) throw Error();
                const next=Object.assign({},root.defaults);
                for (const k of Object.keys(next)) if (root.valid(k,data[k])) next[k]=data[k];
                root.prefs=next;
                root.writable=true;
                root.issue="";
            } catch (_) {
                root.prefs=root.defaults;
                root.writable=false;
                root.issue="El archivo de apariencia no es válido. Se mantienen los valores privados.";
            }
        }
        onLoadFailed: error => {
            if (root.saving) return;
            root.prefs=root.defaults;
            root.writable=error===FileViewError.FileNotFound;
            root.issue=root.writable?"":"No se pudo leer el estilo del bloqueo.";
        }
        onSaved: {
            root.saving=false;
            root.issue="";
            if(root.pending){root.pending=false;root.save();}
        }
        onSaveFailed: {
            root.saving=false; root.pending=false;
            root.issue="No se ha podido guardar el estilo del bloqueo.";
        }
    }
}
