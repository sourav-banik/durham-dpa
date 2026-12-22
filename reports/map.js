function(el, x, data) {
  const map = this;
  const tracts = HTMLWidgets.dataframeToD3(data.tracts);
  const city = HTMLWidgets.dataframeToD3(data.city);
  const losses = HTMLWidgets.dataframeToD3(data.losses);
  const get = id => document.getElementById(id);
  const number = n => n.toLocaleString("en-US");
  const pct = n => n.toFixed(2) + "%";
  const buttons = document.querySelectorAll("#profiles button");
  let household = "B";
  let increase = 0;

  get("scale").innerHTML = ["0–<5%", "5–<15%", "15–<30%", "30–<50%", "50%+"]
    .map((label,i) => '<span style="border-color:' + data.colours[i] + '">' + label + '</span>').join("");
  get("chart").alt = city.map(c => "Household " + c.household + " from " + pct(c.pct_without) +
    " without help to " + pct(c.pct_with_option) + " with help available.").join(" ");

  // Each popup uses the saved baseline shares and the selected tax run.
  function popup(row) {
    const line = (name, value) => "<div>" + name + "<b>" + value + "</b></div>";
    let html = "<strong>Tract " + row.tract + " · Household " + household + "</strong>";
    html += line("Recorded sales", row.retained_sales) + line("Usable sales", row.usable_sales);
    if (!row.usable_sales) return html + "<div>No data for affordability</div>";
    if (row.usable_sales < 10) html += '<div class="note">Small sample · Fewer than 10 sales</div>';
    const loss = losses.find(l => l.household === household && l.GEOID === row.GEOID && l.value === increase);
    html += line("Without help", pct(row.pct_without)) + line("With help available", pct(row.pct_with_option));
    html += line("Newly affordable", row.additional_homes + " (" + pct(row.gain_pp) + ")");
    html += '<div class="tax">Tax increase <b>' + Math.round(100 * increase) + '%</b></div>';
    return html + line("Homes lost", loss.lost_homes + " of " + row.affordable_with_option);
  }

  // Aggregate the same tract losses for the three citywide rows.
  function showLosses() {
    increase = Number(get("tax").value);
    get("losses").innerHTML = city.map(c => {
      const lost = losses.filter(l => l.household === c.household && l.value === increase)
        .reduce((sum,l) => sum + l.lost_homes, 0);
      const count = c.affordable_with_option;
      const share = count ? pct(100 * lost / count) : "Unavailable";
      return '<tr class="' + (c.household === household ? "active" : "") + '"><td>' + c.household +
        "</td><td>" + number(count) + "</td><td>" + lost + "</td><td>" + share + "</td></tr>";
    }).join("");
    if (openPopup) openPopup.update();
  }

  function selectHousehold(id) {
    map.closePopup();
    household = id;
    buttons.forEach(b => b.setAttribute("aria-pressed", b.textContent === id));
    get("selected").textContent = id;
    const c = city.find(c => c.household === id);
    get("overview").innerHTML = '<div class="eyebrow">Household ' + id + " · $" + number(c.annual_income) +
      " annual income</div><strong>" + number(c.additional_homes) + " newly affordable homes</strong>" +
      number(c.affordable_without) + " → " + number(c.affordable_with_option) + " of " + number(c.usable_sales) +
      " sales · +" + c.gain_pp.toFixed(2) + " percentage points";
    tracts.filter(row => row.household === id).forEach(row => {
      const layer = map.layerManager.getLayer("shape",row.GEOID);
      const small = row.usable_sales > 0 && row.usable_sales < 10;
      layer.setStyle({fillColor: row.fill, color: small ? "#94581c" : "white", dashArray: small ? "3 3" : null});
      layer.bindPopup(() => popup(row), {maxWidth: 280});
    });
    showLosses();
  }
  buttons.forEach(b => b.onclick = () => selectHousehold(b.textContent));
  get("tax").onchange = showLosses;
  let openPopup;
  map.on("popupopen", e => openPopup = e.popup);
  map.on("popupclose", () => openPopup = null);
  const bounds = L.featureGroup(tracts.filter(r => r.household === household)
    .map(r => map.layerManager.getLayer("shape",r.GEOID))).getBounds();
  function fit() { map.fitBounds(bounds, {padding: [12,12], animate: false}); }
  const reset = L.control({position: "bottomright"});
  reset.onAdd = function() {
    const btn = L.DomUtil.create("button");
    btn.textContent = "Fit";
    btn.title = "Show all tracts";
    btn.onclick = fit;
    L.DomEvent.disableClickPropagation(btn);
    return btn;
  };
  reset.addTo(map);
  selectHousehold(household);
  map.on("resize",fit);
  fit();
}
