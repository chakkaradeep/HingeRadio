(function () {
  var input = document.getElementById("q");
  var status = document.getElementById("status");
  var list = document.getElementById("results");
  var stations = null;

  fetch("stations.json").then(function (r) { return r.json(); }).then(function (d) {
    stations = d.stations;
    render();
  }).catch(function () { status.textContent = "The station list could not be loaded."; });

  input.addEventListener("input", render);

  function normalise(s) { return s.trim().toLowerCase().replace(/\s+/g, " "); }

  function render() {
    var q = normalise(input.value);
    list.textContent = "";
    if (q.length < 2) { status.textContent = "Type a call sign, town or state."; return; }
    if (!stations) { return; }
    var first = [], rest = [];
    for (var i = 0; i < stations.length; i++) {
      var s = stations[i];
      if (s.call.toLowerCase().indexOf(q) === 0) { first.push(s); }
      else if (s.town.toLowerCase().indexOf(q) !== -1 || s.state.toLowerCase().indexOf(q) !== -1) { rest.push(s); }
    }
    var shown = first.concat(rest).slice(0, 50);
    status.textContent = shown.length ? "" : "No stations match.";
    shown.forEach(function (s) {
      var li = document.createElement("li");
      var call = document.createElement("span");
      call.className = "call";
      call.textContent = s.call;
      var meta = document.createElement("span");
      meta.className = "meta";
      meta.textContent = " " + s.frequency.toFixed(1) + " MHz · " + s.town + ", " + s.state + " · ";
      var a = document.createElement("a");
      a.href = s.website;
      a.rel = "noopener";
      a.textContent = "Official site ↗";
      li.appendChild(call);
      li.appendChild(meta);
      li.appendChild(a);
      if (s.listsLinks) {
        var note = document.createElement("span");
        note.className = "meta";
        note.textContent = " · lists links for other players";
        li.appendChild(note);
      }
      list.appendChild(li);
    });
  }
})();
