# Subflow Feature

## Overview

The **Subflow** feature enables reusable, nested workflows within parent workflows. It follows the **Composite Pattern** where subflows act as nodes in the parent workflow graph.

## Architecture

### Patterns
- **Composite Pattern**: Subflows are single nodes containing internal workflow structure
- **Event-Driven**: Uses jQuery namespaced events (`click.subflow`, `submit.subflow`) for clean management
- **Modular Design**: Self-contained components with decoupled constants and utilities

### Modes
- **Grid Mode**: Subflow definition and configuration
- **Node Mode**: Subflow appears as a node in parent workflow

## Project Structure

```
features/subflow/
├── config/           # Configuration logic
│   ├── config.js     # Input/output forms
│   └── grid.js       # Grid layout management
├── node.js           # Node integration
├── cdn.js            # CDN entry point
├── index.js          # Feature initialization
└── README.md         # This file
```

## Implementation

### Constants (`constants/subflow.js`)
Key constants used throughout the feature:
- `TYPE`: Subflow type (3)
- `NAME`: Identifier ('subflow')
- `NODE_TYPE`: Node type ('SUBFLOW')
- `NODE_RANGE_ID`: Starting ID (11001)
- `NODES`: Node types (`['INPUT', 'PLACEHOLDER', 'OUTPUT']`)
- `CONFIG_TYPES`: Data type mappings
- `DB_NAME`: Database name ('subflow_definitions')

### Utilities (`utils/subflow.js`)
Utility functions for subflow grid and node management:
- `hasNode(nodeType)`: Check if node type exists in subflow node names
- `getNodePosition(col, row)`: Calculate node position based on column and row
- `calculateLineHeight(maxRow)`: Calculate line height for given number of rows
- `updateLineHeight(container, lineHeight)`: Update line height in DOM container
- `filterNodes(nodes, excludeIds, editor)`: Filter nodes excluding specified IDs
- `getMaxCol(editor)`: Get maximum column in grid
- `getMaxRow(editor)`: Get maximum row in grid
- `createDropdownChoices(data, dataKey)`: Create dropdown choices from configuration data

### Feature Management (`index.js`)
Initializes subflow components based on mode:
- **Grid Mode**: Initializes `wfSubflowGrid` and `wfSubflowConfig`
- **Node Mode**: Initializes `wfSubflowNode`
- **Parameters**: `{ mode, filter, editor }`

## Integration

### Legacy Integration
- Maintains compatibility with existing workflow system
- Uses shared global objects for seamless integration
- `subflowsMeta` passed to `workflowEditor.init()` for metadata access

### Data Flow
1. **Configuration**: User input → Validation → Storage → UI rendering
2. **Node Integration**: Initialization → API calls → State management → Event handling

## API Reference

### wfSubflowConfig

#### Public Methods
- `renderModal(data)`: Render configuration modal with data
- `setData(data)`: Set configuration data
- `getData()`: Get current configuration data
- `getFormData(ruletype)`: Get validated form data for rule type
- `setContextStoreData(nodeObj, store)`: Set context store data for dropdown choices
- `setPlaceholderData(placeholders)`: Set configuration data in placeholders

#### Private Methods
- `_initialize()`: Initialize configuration with first node data
- `_configPlaceholders()`: Configure output node placeholders and refresh
- `_configModalHeader(ruletype)`: Configure modal header based on rule type
- `_postData(configs, ruletype, isOutput)`: Prepare data for posting with input/output keys

### wfSubflowNode

#### Public Methods
- `showDetail(node)`: Show node detail modal with preview, input, output tabs
- `getSubflowId()`: Get current subflow ID
- `getFormData()`: Get validated form data for node
- `initSubflowSelection()`: Initialize subflow selection modal
- `setPlaceholderData(placeholders, node, labelId)`: Set placeholder data for node

#### Private Methods
- `_bindEvents()`: Bind click events for subflow selection and modal interactions
- `_configModalHeader(subflow)`: Configure modal header with subflow name
- `_handleGridState(node, mode)`: Handle grid state for edit/clone modes
- `_renderIOMapping(config)`: Render input/output mapping in tabs
- `_fetchIOConfig(node)`: Fetch IO configuration via API call
- `_renderPreview(grid, node)`: Render subflow preview canvas
- `_configPlaceholders(node)`: Configure placeholders for node
- `_renderModal(grid, mode)`: Render modal with subflow details

### wfSubflowGrid

#### Public Methods
- `refreshGrid()`: Refresh grid layout and update positions
- `destroy()`: Remove UI nodes and clean up

#### Private Methods
- `_initialize()`: Initialize grid with constants and UI nodes
- `_setupConstants()`: Setup placeholder and output node IDs
- `_getRealNodes(nodes)`: Get real nodes excluding UI nodes
- `_getMaxCol()`: Get maximum column from grid
- `_getMaxRow()`: Get maximum row from grid
- `_positionUINode(node, col)`: Position UI node at specified column
- `_updateVerticalLineHeights()`: Update vertical line heights
- `_createUINode(config)`: Create UI node with configurable attributes
- `_createUINodes()`: Create placeholder and output UI nodes
- `_updatePosition()`: Update positions of UI nodes based on grid state

## Usage Examples

### Configuration Modal
```javascript
const configData = { input_data: [...], output_data: [...] };
workflowModal.wfSubflowConfig.renderModal(configData);
```

### Form Data
```javascript
const formData = workflowModal.wfSubflowConfig.getFormData('input');
```

### Node Detail
```javascript
const nodeElement = jQuery('.node[block-type="SUBFLOW"]');
workflowModal.wfSubflowNode.showDetail(nodeElement);
```

### Grid Refresh
```javascript
if (window.isSubflow && editor.wfSubflowGrid) {
    editor.wfSubflowGrid.refreshGrid();
}
```

## Dependencies

### Constants
- `window.SUBFLOW` - Subflow constants
- `window.GRID` - Grid layout constants
- `window.WORKFLOW` - General workflow constants

### Utilities
- `window.SubflowUtils` - Subflow utilities
- `window.WF_UTILS` - General workflow utilities

### Templates
- Loaded via `cdn.js` using Sprockets `//= require` directives

## Event Handling

Uses namespaced events for clean management:

```javascript
// Event binding
jQuery(document).on('click.subflow', '.node[block-type="SUBFLOW"]', handler);
jQuery(document).on('submit.subflow', '.subflow-config-form', handler);

// Event cleanup
jQuery(document).off('subflow');
```
