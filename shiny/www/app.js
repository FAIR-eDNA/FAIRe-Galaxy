// The method details to keep (step d): the ticked boxes, reported to the server as their row numbers.
(function () {
  function report() {
    var kept = [];
    document.querySelectorAll('.md-keep:checked').forEach(function (el) {
      kept.push(parseInt(el.id.replace('md_keep_', ''), 10));
    });
    // an env_ term's list gives the row of the ENVO class chosen, if any
    document.querySelectorAll('select.md-env').forEach(function (el) {
      if (el.value) kept.push(parseInt(el.value, 10));
    });
    if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue('md_kept', kept);
  }
  // Below an env_ term's list: the chosen class's ENVO definition and its sentence from the methods
  function about(sel) {
    var box = document.getElementById('md_env_about_' + sel.dataset.term), o = sel.selectedOptions[0];
    if (!box || !o) return;
    box.textContent = '';
    function line(label, text) {
      var div = document.createElement('div'); div.className = 'md-note';
      if (label) { var b = document.createElement('b'); b.textContent = label + ' '; div.appendChild(b); }
      div.appendChild(document.createTextNode(text)); box.appendChild(div);
    }
    if (!o.value) { line('', o.dataset.none || ''); return; }
    line('ENVO:', o.dataset.def || 'no definition in ENVO');
    if (o.dataset.evidence) line('From your methods:', o.dataset.evidence);
  }
  document.addEventListener('change', function (e) {
    if (!e.target || !e.target.classList) return;
    if (e.target.classList.contains('md-env')) about(e.target);
    if (e.target.classList.contains('md-keep') || e.target.classList.contains('md-env')) report();
  });
  // Shiny announces its connection as a jQuery event, which addEventListener does not hear, so the handler is
  // registered once the page has loaded (Shiny takes handlers before it connects)
  function tick(msg) {
    var on = Array.isArray(msg) ? msg[0] : msg;   // R may send a one-item list
    // "reliable" ticks only the values found reliably: the others each need their own tick
    document.querySelectorAll('.md-keep').forEach(function (el) {
      if (on === 'reliable') { if (el.dataset.tier === 'reliable') el.checked = true; } else { el.checked = !!on; }
    });
    // an env_ term's list goes back to None of these
    if (!on) document.querySelectorAll('select.md-env').forEach(function (el) { el.value = ''; about(el); });
    report();
  }
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler) Shiny.addCustomMessageHandler('md_tick', tick);
  });
  // The values found reliably arrive ticked: report them once the list is on the page
  if (window.jQuery) jQuery(document).on('shiny:value', function (e) {
    if (e.name === 'details_result') setTimeout(function () {
      document.querySelectorAll('select.md-env').forEach(about); report();
    }, 0);
  });
})();

// Leaving or reloading the page ends the session and deletes its files, so the browser asks first while
// there are files or results (the server says when there are).
(function () {
  window.faireHasWork = false;
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler)
      Shiny.addCustomMessageHandler('has_work', function (on) { window.faireHasWork = Array.isArray(on) ? !!on[0] : !!on; });
  });
  window.addEventListener('beforeunload', function (e) {
    if (!window.faireHasWork) return;
    e.preventDefault();
    e.returnValue = '';
  });
})();

// The status of each FAIRe mapper step, from the journey (R/journey.R), shown after its name in the step
// list: a sign and a word, as in the journey bar, so it does not rest on colour alone.
(function () {
  var SIGN = {done: '\u2713', todo: '!', stale: '\u21bb', blocked: '\u2026', optional: '\u25cb', skip: '\u2013'};
  function show(st) {
    document.querySelectorAll('#mapper_steps .nav-link').forEach(function (a) {
      var key = (a.textContent.trim().match(/^([a-e])\./) || [])[1];
      if (!key) return;
      var s = st[key];
      var tag = a.querySelector('.step-status');
      if (!s || !s.status) { if (tag) tag.remove(); return; }
      if (!tag) { tag = document.createElement('span'); a.appendChild(tag); }
      tag.className = 'step-status st-' + s.status;
      tag.textContent = (SIGN[s.status] || '') + ' ' + s.word;
      tag.title = s.detail || '';
    });
  }
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler) Shiny.addCustomMessageHandler('step_status', show);
  });
})();

// An error about a field is shown under it too, and the field is brought into view; the note goes when the
// field changes. A check made as you type (field_check) shows a note under the field, or clears it.
(function () {
  function holder(id) {
    var el = document.getElementById(id);
    if (!el) return null;
    return el.closest('.shiny-input-container') || el.closest('.form-group') || el.parentElement;
  }
  function note(id, msg, cls) {
    var h = holder(id);
    if (!h) return;
    var old = h.querySelector(':scope > .' + cls);
    if (old) old.remove();
    h.classList.toggle('has-' + cls, !!msg);
    if (!msg) return;
    var d = document.createElement('div');
    d.className = cls;
    d.setAttribute('role', cls === 'field-error' ? 'alert' : 'status');
    d.textContent = msg;
    h.appendChild(d);
    if (cls === 'field-error') {
      h.scrollIntoView({block: 'center', behavior: 'smooth'});
      var clear = function () { note(id, '', cls); h.removeEventListener('change', clear); h.removeEventListener('input', clear); };
      h.addEventListener('change', clear);
      h.addEventListener('input', clear);
    }
  }
  document.addEventListener('DOMContentLoaded', function () {
    if (!(window.Shiny && Shiny.addCustomMessageHandler)) return;
    Shiny.addCustomMessageHandler('field_error', function (m) { note(m.id, m.msg, 'field-error'); });
    Shiny.addCustomMessageHandler('field_check', function (m) { note(m.id, m.msg, 'field-check'); });
  });
})();

// Accessibility: focus goes back to the button that opened a dialog (such as a file preview) when it
// closes, and icons that only decorate a label are hidden from screen readers.
(function () {
  var opener = null;
  document.addEventListener('focusin', function (e) {
    if (!e.target.closest('.modal')) opener = e.target;
  });
  if (window.jQuery) {
    jQuery(document).on('hidden.bs.modal', function () {
      if (opener && document.body.contains(opener)) opener.focus();
    });
  }
  function quietIcons(root) {
    (root || document).querySelectorAll('i.fa[aria-label], i.fas[aria-label], i.far[aria-label], i.fa-solid[aria-label]')
      .forEach(function (i) {
        if (i.getAttribute('role') === 'img') return;
        i.removeAttribute('aria-label');
        i.setAttribute('aria-hidden', 'true');
      });
  }
  document.addEventListener('DOMContentLoaded', function () { quietIcons(); });
  if (window.jQuery) jQuery(document).on('shiny:value shiny:message', function () { setTimeout(quietIcons, 0); });

  // A table that scrolls can be scrolled from the keyboard: its scrolling part takes focus.
  if (window.jQuery) {
    jQuery(document).on('init.dt draw.dt', function (e, settings) {
      jQuery(settings.nTableWrapper).find('.dataTables_scrollBody').attr('tabindex', '0');
    });
  }
})();

// Sample types: Other already includes every sample type's fields, so it is ticked on its own. Ticking Other
// clears the other boxes, and ticking another box clears Other. Shiny reads the boxes when the clicked box
// changes, so a change event is sent again once the boxes are set.
(function () {
  var groups = ['fa_sample_type', 'map_sample_types'];
  document.addEventListener('change', function (e) {
    var box = e.target;
    if (!box || box.type !== 'checkbox' || !box.checked) return;
    var group = box.closest('.shiny-input-checkboxgroup');
    if (!group || groups.indexOf(group.id) < 0) return;
    var cleared = false;
    group.querySelectorAll('input[type=checkbox]').forEach(function (other) {
      if (other === box || !other.checked) return;
      if (box.value === 'other' || other.value === 'other') { other.checked = false; cleared = true; }
    });
    if (cleared && window.jQuery) window.jQuery(box).trigger('change');
  });
})();

// Brings an output into view, such as the workbook after it is written from the button below the tables
(function () {
  document.addEventListener('DOMContentLoaded', function () {
    if (!(window.Shiny && Shiny.addCustomMessageHandler)) return;
    Shiny.addCustomMessageHandler('scroll_to', function (id) {
      var el = document.getElementById(Array.isArray(id) ? id[0] : id);
      if (el) el.scrollIntoView({block: 'start', behavior: 'smooth'});
    });
  });
})();

// After going to a stage from the journey bar or the next-step card, the page starts at its top and keyboard
// focus moves to its first heading, or to the part named (the missing project terms, say).
(function () {
  function land(id) {
    setTimeout(function () {
      var to = id && document.getElementById(Array.isArray(id) ? id[0] : id);
      if (!to) {
        var panes = Array.prototype.filter.call(document.querySelectorAll('.tab-pane.active'), function (p) { return p.offsetParent !== null; });
        var pane = panes[panes.length - 1];
        to = pane && pane.querySelector('.card-header, h4, h5');
        window.scrollTo({top: 0});
      } else {
        to.scrollIntoView({block: 'start', behavior: 'smooth'});
      }
      if (to) { if (!to.hasAttribute('tabindex')) to.setAttribute('tabindex', '-1'); to.focus({preventScroll: true}); }
    }, 350);
  }
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler) Shiny.addCustomMessageHandler('after_go', land);
  });
})();

// c. Review: a row whose decision is changed stays in view when its group (the mapper's accepted matches, or
// the decisions carried over) is hidden
document.addEventListener('change', function (e) {
  var row = e.target && e.target.closest && e.target.closest('#review-grid .rv-row');
  if (row && e.target.tagName === 'SELECT') row.classList.add('rv-changed');
});

// Bootstrap 5.2 and later open a navbar menu when a tab inside it is shown, which leaves Make a workbook
// dropped down over the page each time the Next step box, the journey bar or a Start page link opens a
// FAIRe mapper step. The menu is for choosing; once a tab is shown, any open navbar menu is closed.
(function () {
  function closeMenus() {
    document.querySelectorAll('.navbar .dropdown-menu.show').forEach(function (m) {
      var outer = m.closest('.dropdown');
      var toggle = outer && outer.querySelector('.dropdown-toggle');
      m.classList.remove('show');
      if (toggle) { toggle.classList.remove('show'); toggle.setAttribute('aria-expanded', 'false'); }
      if (outer) outer.removeAttribute('aria-expanded');
    });
  }
  document.addEventListener('shown.bs.tab', function () { setTimeout(closeMenus, 0); });
  if (window.jQuery) jQuery(document).on('shown.bs.tab', function () { setTimeout(closeMenus, 0); });
})();

// c. Review: opens or closes a fold of rows (the high-confidence matches, or the decisions carried over),
// and tells the app, so the fold stays as it is when the review is drawn again
window.faireToggleGroup = function (id) {
  var btn = document.getElementById(id + '_btn'), rows = document.getElementById(id + '_rows');
  if (!btn || !rows) return;
  var open = btn.getAttribute('aria-expanded') !== 'true';
  btn.setAttribute('aria-expanded', open ? 'true' : 'false');
  rows.classList.toggle('collapsed', !open);
  if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue(id, open);
};

// The next step, floating at the foot of the window (journey.R, next_float_ui) and on the next-step card. On
// the page of the step, the floating button takes the label of the step's own button and presses it, so the
// person need not scroll to find it; elsewhere it goes to that page. Either way the step's button is then
// brought into view and ringed in the next-step colour.
(function () {
  function visible(el) { return el && el.offsetParent !== null; }
  // A step's button can sit in a closed section of its page (d.'s Find primers): it counts as on the page
  // when that section is, and the section is opened before the button is pressed
  function folded(el) {
    var c = el && el.closest('.accordion-collapse');
    return c && !c.classList.contains('show') && visible(c.closest('.accordion-item')) ? c : null;
  }
  function onPage(el) { return el && !el.disabled && (visible(el) || !!folded(el)); }
  function open(el, then) {
    var c = folded(el);
    if (!c) return then();
    var t = c.closest('.accordion-item').querySelector('.accordion-button');
    if (t) t.click();
    setTimeout(then, 450);
  }
  // The button to press next (the next step's do, from the server), ringed until it is pressed: a few pulses
  // when it is ringed, then a steady ring. A button in a closed section rings the section's heading.
  var cueId = '';
  function cue() {
    var el = cueId && document.getElementById(cueId);
    var t = onPage(el) ? (folded(el) ? folded(el).closest('.accordion-item').querySelector('.accordion-button') : el) : null;
    Array.prototype.forEach.call(document.querySelectorAll('.next-cue'), function (x) { if (x !== t) x.classList.remove('next-cue'); });
    if (t && !t.classList.contains('next-cue')) t.classList.add('next-cue');
  }
  function refresh() {
    cue();
    var b = document.querySelector('.next-float .nf-go');
    if (!b) return;
    var own = b.dataset.do && document.getElementById(b.dataset.do);
    var here = onPage(own);
    var label = here ? own.textContent.trim() : b.dataset.goLabel;
    if (b.textContent !== label) b.textContent = label;
    b.dataset.mode = here ? 'do' : 'go';
  }
  function ring(id, delay) {
    setTimeout(function () {
      var el = id && document.getElementById(id);
      if (!onPage(el)) return;
      if (folded(el)) return open(el, function () { ring(id, 0); });
      el.scrollIntoView({block: 'center', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth'});
      el.classList.add('next-ring');
      setTimeout(function () { el.classList.remove('next-ring'); }, 4000);
    }, delay);
  }
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.nf-go');
    if (b) {
      var own = b.dataset.do && document.getElementById(b.dataset.do);
      if (b.dataset.mode === 'do' && onPage(own)) {
        open(own, function () { own.scrollIntoView({block: 'center'}); own.click(); });
      } else {
        Shiny.setInputValue('journey_go', b.dataset.target, {priority: 'event'});
        ring(b.dataset.do, 800);
      }
      return;
    }
    var card = e.target.closest && e.target.closest('.next-step-card [data-do]');
    if (card) ring(card.dataset.do, 800);   // its own onclick goes to the page
  });
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler)
      Shiny.addCustomMessageHandler('next_cue', function (id) { cueId = id || ''; setTimeout(refresh, 50); });
    if (window.jQuery) jQuery(document).on('shiny:idle shiny:value shown.bs.tab shown.bs.collapse hidden.bs.collapse', function () { setTimeout(refresh, 50); });
    setInterval(refresh, 1500);   // a tab shown by other means, or a button enabled
  });
})();

// From a problem on the Check page to a row of the review in c.: its fold opened if it is closed, then the
// row brought into view, ringed and its decision focused
(function () {
  function ring(id) {
    setTimeout(function () {
      var sel = document.getElementById(Array.isArray(id) ? id[0] : id);
      if (!sel) return;
      var fold = sel.closest('.rv-group.collapsed');
      if (fold) window.faireToggleGroup(fold.id.replace(/_rows$/, ''));
      var row = sel.closest('.rv-row') || sel;
      row.scrollIntoView({block: 'center', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth'});
      row.classList.add('next-ring');
      setTimeout(function () { row.classList.remove('next-ring'); }, 4000);
      sel.focus({preventScroll: true});
    }, 600);
  }
  document.addEventListener('DOMContentLoaded', function () {
    if (window.Shiny && Shiny.addCustomMessageHandler) {
      Shiny.addCustomMessageHandler('ring_review', ring);
      // a project value to correct, from the Check page: its row of the table in d. (term and assay), found
      // once the table is drawn, brought into view, ringed and its Value cell ready to edit with a double click
      Shiny.addCustomMessageHandler('ring_pv', function (m) {
        var tries = 0;
        (function find() {
          var rows = Array.prototype.slice.call(document.querySelectorAll('#pv_table tbody tr'));
          var row = rows.filter(function (r) {
            return r.cells.length > 3 && r.cells[1].innerText.trim() === m.term && r.cells[3].innerText.trim() === (m.assay || '');
          })[0];
          if (!row) { if (++tries < 20) setTimeout(find, 300); return; }
          row.scrollIntoView({block: 'center', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth'});
          row.classList.add('next-ring', 'pv-to-correct');
          row.cells[2].setAttribute('title', 'Double-click to correct the value');
          setTimeout(function () { row.classList.remove('next-ring'); }, 6000);
        })();
      });
    }
  });
})();

// The values a FAIRe term allows (R/vocab.R). A box for env_broad_scale, env_local_scale or env_medium
// searches ENVO as the person types: the server sends back the closest classes, and picking one writes it
// as "label [ENVO:id]". A FAIRe term's name in the Check page's table, or a link to a term, opens the FAIRe
// terms panel at that term. The project value box follows the term chosen for it.
(function () {
  var ENVO = ['env_broad_scale', 'env_local_scale', 'env_medium'], timer, nextId = 1;
  function hitsBox(input) {
    var box = input.nextElementSibling;
    if (!box || !box.classList.contains('envo-hits')) {
      box = document.createElement('div'); box.className = 'envo-hits'; input.parentNode.insertBefore(box, input.nextSibling);
    }
    return box;
  }
  function search(input) {
    var q = input.value.trim();
    if (!input.dataset.envoId) input.dataset.envoId = 'envo' + (nextId++);
    // a value already in "label [ENVO:id]" form, a missing-value term, or too short a wording: no search
    if (q.length < 2 || /\[ENVO:\d{7,8}\]$/.test(q) || /^(missing|not applicable)/i.test(q)) { hitsBox(input).innerHTML = ''; return; }
    Shiny.setInputValue('envo_q', { id: input.dataset.envoId, term: input.dataset.envo, q: q, n: Math.random() }, { priority: 'event' });
  }
  document.addEventListener('input', function (e) {
    var el = e.target;
    if (el && el.matches && el.matches('input[data-envo]')) { clearTimeout(timer); timer = setTimeout(function () { search(el); }, 250); }
  });
  document.addEventListener('click', function (e) {
    var hit = e.target.closest && e.target.closest('.envo-hits button.hit');
    if (hit) {
      var box = hit.closest('.envo-hits'), input = box.previousElementSibling;
      input.value = hit.dataset.value; box.innerHTML = ''; input.focus();
      input.dispatchEvent(new Event('input', { bubbles: true }));   // the box's own oninput records the value
      input.dispatchEvent(new Event('change', { bubbles: true }));
      return;
    }
    var t = e.target.closest && e.target.closest('.faire-term, #fairefier_issues td.ck-term');
    if (t && window.Shiny) {
      e.preventDefault();
      var term = t.dataset.term || t.textContent.split(/,| \+ /)[0].trim();
      Shiny.setInputValue('open_terms', { term: term, n: Math.random() }, { priority: 'event' });
    }
  });
  document.addEventListener('DOMContentLoaded', function () {
    if (!(window.Shiny && Shiny.addCustomMessageHandler)) return;
    Shiny.addCustomMessageHandler('envo_hits', function (m) {
      var input = document.querySelector('input[data-envo-id="' + m.id + '"]');
      if (input && input.value.trim() === m.q) hitsBox(input).innerHTML = m.html;   // not if typed on meanwhile
    });
  });
  // The project value box (d): FAIRe's values for the chosen term, or a search of ENVO
  if (window.jQuery) jQuery(document).on('shiny:inputchanged', function (e) {
    if (e.name === 'pv_add') { var h = document.querySelector('#pv_value + .envo-hits'); if (h) h.innerHTML = ''; return; }
    if (e.name !== 'pv_term') return;
    var v = document.getElementById('pv_value'), t = String(e.value || '');
    if (!v) return;
    v.setAttribute('list', 'vl-' + t.replace(/[^A-Za-z0-9_-]/g, '_')); v.setAttribute('autocomplete', 'off');
    if (ENVO.indexOf(t) >= 0) v.dataset.envo = t; else delete v.dataset.envo;
    v.placeholder = ENVO.indexOf(t) >= 0 ? 'a word to search ENVO, such as sea' : '';
  });
})();
