function TabMenu($ele) {
    this.ele = $ele;
    this.tablist = this.ele.querySelector("[role='tablist']");
    this.tabs = $ele.querySelectorAll('[role="tab"]');
    this.panels = $ele.querySelectorAll('[role="tabpanel"]');

    for (var i = 0; i < this.tabs.length; ++i) {
        this.addListeners(i);
    };
}
TabMenu.keys = {
    end: 35,
    home: 36,
    left: 37,
    up: 38,
    right: 39,
    down: 40,
    enter: 13,
    space: 32
};
TabMenu.direction = {
    37: -1,
    38: -1,
    39: 1,
    40: 1
};
TabMenu.prototype.addListeners = function (index) {
    var $that = this;
    this.tabs[index].addEventListener('click', function (e) {
        TabMenu.clickEventListener(e, $that)
    });
    this.tabs[index].addEventListener('keydown', function (e) {
        TabMenu.keydownEventListener(e, $that)
    });
    this.tabs[index].addEventListener('keyup', function (e) {
        TabMenu.keyupEventListener(e, $that)
    });

    this.tabs[index].index = index;
};

TabMenu.clickEventListener = function (event, $that) {
    var tab = event.target;
    TabMenu.activateTab(tab, false, $that);
};

TabMenu.keydownEventListener = function (event, $that) {
    var key = event.keyCode;
    switch (key) {
        case TabMenu.keys.end:
            event.preventDefault();
            TabMenu.focusLastTab($that);
            break;
        case TabMenu.keys.home:
            event.preventDefault();
            TabMenu.focusFirstTab($that);
            break;
        case TabMenu.keys.up:
        case TabMenu.keys.down:
            TabMenu.determineOrientation(event, $that);
            break;
    };
};

TabMenu.keyupEventListener = function (event, $that) {
    var key = event.keyCode;
    switch (key) {
        case TabMenu.keys.left:
        case TabMenu.keys.right:
            TabMenu.determineOrientation(event, $that);
            break;
        case TabMenu.keys.enter:
        case TabMenu.keys.space:
            TabMenu.activateTab(event.target, true, $that);
            break;
    };
};

TabMenu.determineOrientation = function (event, $that) {
    var key = event.keyCode;
    var vertical = $that.tablist.getAttribute('aria-orientation') == 'vertical';
    var proceed = false;
    if (vertical) {
        if (key === TabMenu.keys.up || key === TabMenu.keys.down) {
            event.preventDefault();
            proceed = true;
        };
    } else {
        if (key === TabMenu.keys.left || key === TabMenu.keys.right) {
            proceed = true;
        };
    };

    if (proceed) {
        TabMenu.switchTabOnArrowPress(event, $that);
    };
};

TabMenu.switchTabOnArrowPress = function (event, $that) {
    var pressed = event.keyCode;

    if (TabMenu.direction[pressed]) {
        var target = event.target;
        if (target.index !== undefined) {
            var tabs = $that.tabs;
            if (tabs[target.index + TabMenu.direction[pressed]]) {
                tabs[target.index + TabMenu.direction[pressed]].focus();
            } else if (pressed === TabMenu.keys.left || pressed === TabMenu.keys.up) {
                TabMenu.focusLastTab($that);
            } else if (pressed === TabMenu.keys.right || pressed == TabMenu.keys.down) {
                TabMenu.focusFirstTab($that);
            };
        };
    };
};

TabMenu.activateTab = function (tab, setFocus, $that) {
    setFocus = setFocus || true;
    TabMenu.deactivateTabs(tab, $that);

    tab.removeAttribute('tabindex');
    tab.setAttribute('aria-selected', 'true');
    tab.classList.add("active");

    var controls = tab.getAttribute('aria-controls');
    var tabPanel = document.getElementById(controls)
    tabPanel.removeAttribute('hidden');
    tabPanel.classList.add("active");
    if (setFocus) {
        tab.focus();
    };
};

TabMenu.deactivateTabs = function (tab, $that) {
    var tabs = $that.tabs;
    for (t = 0; t < tabs.length; t++) {
        var $tab = tabs[t];
        $tab.setAttribute('tabindex', '-1');
        $tab.setAttribute('aria-selected', 'false');
        $tab.classList.remove("active");
    };

    var panels = $that.panels;
    for (p = 0; p < panels.length; p++) {
        var $panel = panels[p];
        $panel.setAttribute('hidden', 'hidden');
        $panel.classList.remove("active");
    };
};

TabMenu.focusFirstTab = function ($that) {
    var tabs = $that.tabs;
    tabs[0].focus();
};

TabMenu.focusLastTab = function ($that) {
    var tabs = $that.tabs;
    tabs[tabs.length - 1].focus();
};
