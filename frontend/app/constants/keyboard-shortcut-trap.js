/*const excludeSelectors = ['input', 'button', 'textarea', '.custom-checkbox', '.ember-basic-dropdown-trigger'];

const excludeKeys = [27];

export {
  excludeSelectors,
  excludeKeys
};
*/

export const commonPreventElems = [
	'input',
	'[contenteditable="true"]',
	'textarea',
  '.ember-basic-dropdown-trigger'
]

const MODIFIER_KEYS = {
  ALT: 'Alt',
  SHIFT: 'Shift',
  CMD: 'cmd', // cmd is Meta in mac os, and Ctrl in window/linux
  RETURN: 'Enter',
}

const PRIMARY_KEYS = {
  KEYG: 'g',
  SEARCH: '/'
}

// routes
const GOTO_TAB = [{
  key: 'g d',
  path: 'dashboard'
},
{
  key: 'g t',
  path: 'tickets'
},
{
  key: 'g p',
  path: 'problems'
},
{
  key: 'g c',
  path: 'changes'
},
{
  key: 'g l',
  path: 'releases'
},
{
  key: 'g j',
  path: 'projects'
},
{
  key: 'g i',
  path: 'inventory'
},
{
  key: 'g u',
  path: 'software'
},
{
  key: 'g o',
  path: 'contracts'
}
]

const MODULE_SHORTCUT_MAPPING = GOTO_TAB.reduce((obj, goto_obj) => {
  obj[goto_obj.key.split(' ')[1]] = goto_obj.path;
  return obj;
}, {})

const COMMON_SHORTCUTS = {
  NOTE: 'n',
  NOTE_CAPITAL: 'N',
  TASK: 't',
  DELETE: '#',
  PICKUP: '@',
  UNDO: 'z'
}

const TABLE_SHORTCUTS = {
  ARROW_LEFT: 'ArrowLeft',
  ARROW_RIGHT: 'ArrowRight',
  KEYJ: 'j',
  ARROW_UP: 'ArrowUp',
  KEYK: 'k',
  ARROW_DOWN: 'ArrowDown',
  SELECT: 'x'
}

const TICKET_LIST = {
  SPAM: '!',
  CLOSE: '~',
  REPLY: 'r',
  REPLY_CAPITAL: 'R',
  FORWARD: 'f',
  FORWARD_CAPITAL: 'F'
};

const MODULE_LIST = {
	SPACE: ' '
};

const MODULE_VIEW = {
	ADD_TIME: 'm',
	ADD_TIME_CAPITAL: 'M',
	ESCAPE: 'Escape',
  PROPERTIES: 'p',
  PROPERTIES_CAPITAL: 'P',
  TOGGLE_WATCHER: 'w',
  TOGGLE_WATCHER_CAPITAL: 'W'
};

const TICKET_VIEW = {
	...MODULE_VIEW,
	EXPAND: ']',
	SCENARIOS: 's',
	SCENARIOS_CAPITAL: 'S',
	COLLABORATION: 'd',
	COLLABORATION_CAPITAL: 'D',
	TOGGLE_WATCHER: 'w',
	TOGGLE_WATCHER_CAPITAL: 'W',
	ACTIVITIES: '}'
};

// TODO: This will be used in keyboard shortcuts modal page, when implemented in Ember
const KEYBOARD_BINDINGS_ALL = {
  navigation: [{
    label: 'fs.shortcuts.goto_tab.dashboard',
    key: 'g d'
  },
  {
    label: 'fs.shortcuts.goto_tab.tickets',
    key: 'g t'
  },
  {
    label: 'fs.shortcuts.goto_tab.problems',
    key: 'g p'
  },
  {
    label: 'fs.shortcuts.goto_tab.changes',
    key: 'g c'
  },
  {
    label: 'fs.shortcuts.goto_tab.releases',
    key: 'g l'
  },
  {
    label: 'fs.shortcuts.goto_tab.projects',
    key: 'g j'
  },
  {
    label: 'fs.shortcuts.goto_tab.inventory',
    key: 'g i'
  },
  {
    label: 'fs.shortcuts.goto_tab.software',
    key: 'g u'
  },
  {
    label: 'fs.shortcuts.goto_tab.contracts',
    key: 'g o'
  }
  ],
  commonShortcuts: [
    {
      label: 'fs.shortcuts.ticket_detail_list_common.prev_next',
			key: 'Alt+ArrowLeft',
			keyText: 'Alt+Left'
    },
    {
      label: 'fs.shortcuts.ticket_detail_list_common.prev_next',
			key: 'Alt+ArrowRight',
			keyText: 'Alt+Right'
    },
    {
      label: 'fs.shortcuts.ticket_detail_list_common.add_note',
      key: 'n'
    },
    {
      label: 'fs.shortcuts.ticket_detail_list_common.add_task',
      key: 't'
    },
    {
      label: 'fs.shortcuts.ticket_detail_list_common.delete_ticket',
      key: '#'
    },
    {
      label: 'fs.shortcuts.ticket_detail_list_common.pickup',
      key: '@'
    },
    {
      label: 'fs.shortcuts.ticket_list.move_cursor',
      key: 'j'
    },
    {
      label: 'fs.shortcuts.ticket_list.move_cursor',
      key: 'ArrowUp'
    },
    {
      label: 'fs.shortcuts.ticket_list.move_cursor',
      key: 'k'
    },
    {
      label: 'fs.shortcuts.ticket_list.move_cursor',
      key: 'ArrowDown'
    },
    {
      label: 'fs.shortcuts.ticket_list.mark',
      key: 'x',
    },
    {
      label: 'fs.shortcuts.ticket_list.mark',
      key: 'Shift+x',
    }
  ],
  ticketList: [{
    label: 'fs.shortcuts.ticket_list.hovercard',
    key: ' '
  },
  {
    label: 'fs.shortcuts.ticket_detail_list_common.spam',
    key: '!'
  },
  {
    label: 'fs.shortcuts.ticket_detail_list_common.close',
    key: '~'
  },
  {
    label: 'fs.shortcuts.ticket_detail_list_common.close',
    key: 'Alt+~'
  },
  {
    label: 'fs.shortcuts.ticket_detail_list_common.reply',
    key: 'r'
  },
  {
    label: 'fs.shortcuts.ticket_detail_list_common.forward',
    key: 'f'
  }
  ],
  ticketView: [
    {
      label: 'fs.shortcuts.ticket_view.save',
      key: 'Meta+Enter'
    },
    {
      label: 'fs.shortcuts.ticket_view.openDialog',
      key: 'Alt+Meta+Enter'
    },
    {
      label: 'fs.shortcuts.ticket_view.expand',
      key: ']'
    },
    {
      label: 'fs.shortcuts.ticket_view.add_time',
      key: 'm'
    },
    {
      label: 'fs.shortcuts.ticket_view.scenario',
      key: 's'
    }
  ]
}

export {
  MODIFIER_KEYS,
  PRIMARY_KEYS,
  GOTO_TAB,
  MODULE_SHORTCUT_MAPPING,
  TABLE_SHORTCUTS,
  COMMON_SHORTCUTS,
  TICKET_LIST,
	MODULE_LIST,
  TICKET_VIEW,
  MODULE_VIEW,
  KEYBOARD_BINDINGS_ALL
};
