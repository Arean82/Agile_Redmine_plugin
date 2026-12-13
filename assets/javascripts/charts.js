// Plugin-owned SVG charts. No third-party libraries are bundled with the plugin.
(function () {
  var NS = 'http://www.w3.org/2000/svg';
  var COLORS = ['#3880aa', '#4da944', '#f26522', '#c6080d', '#672d8b',
                '#ce1797', '#d9ce00', '#754c24', '#2eb9b4', '#0e2e42'];

  function make(name, attrs) {
    var element = document.createElementNS(NS, name);
    for (var key in attrs) {
      if (Object.prototype.hasOwnProperty.call(attrs, key)) {
        element.setAttribute(key, attrs[key]);
      }
    }
    return element;
  }

  function label(parent, x, y, value, attrs) {
    var element = make('text', { x: x, y: y });
    element.setAttribute('font-size', '10');
    element.setAttribute('fill', '#64748b');
    for (var key in attrs) {
      if (Object.prototype.hasOwnProperty.call(attrs, key)) {
        element.setAttribute(key, attrs[key]);
      }
    }
    element.textContent = value;
    parent.appendChild(element);
    return element;
  }

  function tooltip(parent, value) {
    if (value === undefined || value === null || value === '') { return; }
    var element = document.createElementNS(NS, 'title');
    element.textContent = String(value);
    parent.appendChild(element);
  }

  function pixels(value) {
    if (!value) { return 0; }
    var parsed = parseInt(String(value).replace('px', ''), 10);
    return isNaN(parsed) ? 0 : parsed;
  }

  function hostElement(target) {
    return typeof target === 'string' ? document.querySelector(target) : target;
  }

  function frame(target, defaultWidth, defaultHeight) {
    var host = hostElement(target);
    if (!host) { return null; }
    var style = host.getAttribute('style') || '';
    var width = pixels(host.getAttribute('width')) ||
                pixels((style.match(/width:\s*([0-9]+)px/) || [])[1]) ||
                host.clientWidth || defaultWidth;
    var height = pixels(host.getAttribute('height')) ||
                 pixels((style.match(/height:\s*([0-9]+)px/) || [])[1]) ||
                 host.clientHeight || defaultHeight;

    if (host.tagName && host.tagName.toLowerCase() === 'svg') {
      while (host.firstChild) { host.removeChild(host.firstChild); }
      host.setAttribute('viewBox', '0 0 ' + width + ' ' + height);
      return { svg: host, width: width, height: height };
    }

    while (host.firstChild) { host.removeChild(host.firstChild); }
    var svg = make('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      class: 'scrum-chart-canvas',
      role: 'img'
    });
    svg.style.width = '100%';
    svg.style.height = height + 'px';
    host.appendChild(svg);
    return { svg: svg, width: width, height: height };
  }

  function round(value) {
    return String(Math.round(value * 100) / 100);
  }

  // series: [{name, points: [{y, tooltip}]}], a null y starts a new segment.
  function line(target, series, labels) {
    if (!series || series.length === 0) { return; }
    var box = frame(target, 800, 500);
    if (!box) { return; }
    var padLeft = 48, padRight = 16, padTop = 16, padBottom = 34;
    var plotWidth = Math.max(box.width - padLeft - padRight, 10);
    var plotHeight = Math.max(box.height - padTop - padBottom, 10);
    var max = 0, i, j, k;
    for (i = 0; i < series.length; i++) {
      for (j = 0; j < series[i].points.length; j++) {
        var candidate = series[i].points[j];
        if (candidate && candidate.y > max) { max = candidate.y; }
      }
    }
    if (max <= 0) { max = 1; }

    for (i = 0; i <= 4; i++) {
      var gridY = padTop + plotHeight - (plotHeight * i / 4);
      box.svg.appendChild(make('line', {
        x1: padLeft, y1: gridY, x2: padLeft + plotWidth, y2: gridY, stroke: '#e2e8f0'
      }));
      label(box.svg, padLeft - 6, gridY + 3, round(max * i / 4), { 'text-anchor': 'end' });
    }

    var count = labels ? labels.length : 0;
    for (i = 0; i < series.length; i++) {
      if (series[i].points.length > count) { count = series[i].points.length; }
    }
    var stepX = count > 1 ? plotWidth / (count - 1) : 0;
    var every = Math.ceil(count / 10) || 1;
    for (i = 0; i < count; i++) {
      if (count > 12 && i % every !== 0) { continue; }
      label(box.svg, padLeft + stepX * i, box.height - 12,
            labels && labels[i] !== undefined ? labels[i] : String(i),
            { 'text-anchor': 'middle' });
    }

    for (i = 0; i < series.length; i++) {
      var points = series[i].points;
      var color = COLORS[i % COLORS.length];
      var path = '';
      var segmentOpen = false;
      for (j = 0; j < count; j++) {
        var point = points[j];
        if (!point || point.y === null || point.y === undefined) {
          segmentOpen = false;
          continue;
        }
        var px = padLeft + stepX * j;
        var py = padTop + plotHeight - (plotHeight * (point.y / max));
        path += (segmentOpen ? 'L' : 'M') + px.toFixed(1) + ' ' + py.toFixed(1) + ' ';
        segmentOpen = true;
        var dot = make('circle', { cx: px, cy: py, r: 2.5, fill: color });
        tooltip(dot, point.tooltip || round(point.y));
        box.svg.appendChild(dot);
      }
      if (path === '') { continue; }
      box.svg.appendChild(make('path', {
        d: path, fill: 'none', stroke: color, 'stroke-width': 2,
        'stroke-linejoin': 'round', 'stroke-linecap': 'round'
      }));
    }

    box.svg.appendChild(make('line', {
      x1: padLeft, y1: padTop + plotHeight, x2: padLeft + plotWidth,
      y2: padTop + plotHeight, stroke: '#cbd5e1'
    }));
  }

  // data: [{key, y}]
  function pie(target, data) {
    if (!data || data.length === 0) { return; }
    var total = 0, i;
    for (i = 0; i < data.length; i++) { total += Number(data[i].y) || 0; }
    if (total <= 0) { return; }
    var box = frame(target, 400, 400);
    if (!box) { return; }
    var centreX = box.width / 2;
    var centreY = box.height / 2;
    var radius = Math.max(Math.min(centreX, centreY) - 24, 20);

    var start = -Math.PI / 2;
    for (i = 0; i < data.length; i++) {
      var slice = ((Number(data[i].y) || 0) / total) * Math.PI * 2;
      if (slice <= 0) { continue; }
      var end = start + slice;
      var large = slice > Math.PI ? 1 : 0;
      var x1 = centreX + radius * Math.cos(start);
      var y1 = centreY + radius * Math.sin(start);
      var x2 = centreX + radius * Math.cos(end);
      var y2 = centreY + radius * Math.sin(end);
      var path = make('path', {
        d: 'M' + centreX + ' ' + centreY +
           ' L' + x1.toFixed(1) + ' ' + y1.toFixed(1) +
           ' A' + radius + ' ' + radius + ' 0 ' + large + ' 1 ' + x2.toFixed(1) + ' ' + y2.toFixed(1) + ' Z',
        fill: COLORS[i % COLORS.length], stroke: '#fff', 'stroke-width': 1
      });
      var percent = Math.round(((Number(data[i].y) || 0) / total) * 100);
      tooltip(path, data[i].key + ': ' + round(data[i].y) + ' (' + percent + '%)');
      box.svg.appendChild(path);
      if (slice > 0.4) {
        var midX = centreX + radius * 0.62 * Math.cos(start + slice / 2);
        var midY = centreY + radius * 0.62 * Math.sin(start + slice / 2);
        label(box.svg, midX, midY, percent + '%',
              { 'text-anchor': 'middle', fill: '#fff', 'font-size': '11' });
      }
      start = end;
    }
  }

  // rows: [{key, values: [{x, y}]}]
  function bar(target, rows) {
    if (!rows || rows.length === 0) { return; }
    var categories = [], i, j, k;
    for (i = 0; i < rows.length; i++) {
      for (j = 0; j < rows[i].values.length; j++) {
        if (categories.indexOf(rows[i].values[j].x) === -1) {
          categories.push(rows[i].values[j].x);
        }
      }
    }
    if (categories.length === 0) { return; }
    var box = frame(target, 600, 400);
    if (!box) { return; }

    var rotated = categories.length > 6;
    var padLeft = 48, padRight = 12, padTop = 12;
    var padBottom = rotated ? 90 : 44;
    var plotWidth = Math.max(box.width - padLeft - padRight, 10);
    var plotHeight = Math.max(box.height - padTop - padBottom, 10);
    var max = 0;
    for (i = 0; i < rows.length; i++) {
      for (j = 0; j < rows[i].values.length; j++) {
        if (rows[i].values[j].y > max) { max = rows[i].values[j].y; }
      }
    }
    if (max <= 0) { max = 1; }

    for (i = 0; i <= 4; i++) {
      var gridY = padTop + plotHeight - (plotHeight * i / 4);
      box.svg.appendChild(make('line', {
        x1: padLeft, y1: gridY, x2: padLeft + plotWidth, y2: gridY, stroke: '#e2e8f0'
      }));
      label(box.svg, padLeft - 6, gridY + 3, round(max * i / 4), { 'text-anchor': 'end' });
    }

    var groupWidth = plotWidth / categories.length;
    var barWidth = Math.max(groupWidth / (rows.length + 1), 3);
    for (i = 0; i < categories.length; i++) {
      var groupX = padLeft + groupWidth * i;
      for (j = 0; j < rows.length; j++) {
        var value = null;
        for (k = 0; k < rows[j].values.length; k++) {
          if (rows[j].values[k].x === categories[i]) { value = rows[j].values[k].y; }
        }
        if (value === null) { continue; }
        var barHeight = plotHeight * (value / max);
        var rect = make('rect', {
          x: (groupX + barWidth * j + 1).toFixed(1),
          y: (padTop + plotHeight - barHeight).toFixed(1),
          width: (barWidth - 2).toFixed(1),
          height: barHeight.toFixed(1),
          fill: COLORS[j % COLORS.length]
        });
        tooltip(rect, rows[j].key + ' / ' + categories[i] + ': ' + round(value));
        box.svg.appendChild(rect);
      }
      var anchorX = groupX + groupWidth / 2;
      var anchorY = padTop + plotHeight + 14;
      var text = label(box.svg, anchorX, anchorY, categories[i], { 'text-anchor': 'middle' });
      if (rotated) {
        text.setAttribute('transform', 'rotate(-30 ' + anchorX.toFixed(1) + ' ' + anchorY.toFixed(1) + ')');
      }
    }
  }

  var api = { line: line, pie: pie, bar: bar, colors: COLORS };
  if (typeof window !== 'undefined') { window.ScrumCharts = api; }
  // Exposed for `node --test`; ignored in the browser.
  if (typeof module !== 'undefined' && module.exports) { module.exports = api; }
})();
