/**
 * Constructor function for initializing the AgentPortalEditorFroala instance.
 * @param {Object} config - Configuration object that includes the ID of the editor element and callbacks.
 */
function AgentPortalEditorFroala(config) {
  this.init(config);
}

AgentPortalEditorFroala.prototype  = {
  editorInstance: null,
  /**
   * Initializes the Froala editor with the specified configuration.
   * @param {Object} config - Configuration object containing editor settings and callbacks.
   */
  init: function(config){
    // Get the customized Froala editor options and create a new editor instance.
    var options = this.getFrOptions(config);
    this.editorInstance = new FroalaEditor(config.id, options);
  },
  /**
   * Destroys the current Froala editor instance.
   * Cleans up the editor instance and removes it from the global scope.
   */
  destoryCurrentEditor: function(){
    // Check if the current editor exists, then destroy it and remove the reference.
    if (this.editorInstance) this.editorInstance.destroy();
    agentEditorFroalaInstance = null;
  },
   /**
   * Returns the Froala editor options, customized based on the provided configuration.
   * @param {Object} config - Configuration object that may contain event handlers and other options.
   * @returns {Object} - A merged options object for the Froala editor.
   */
  getFrOptions: function(config){
    var options = Object.assign({}, FROALA_EDITOR_OPTIONS);
    if(this.constants.RTL_LANGUAGES.includes(I18n.currentLocale())) options.direction = 'rtl';
    options = Object.assign(options, config.options);
    options.events = Object.assign(options.events, {
      initialized: function() {
        listenToAddChildNodes(); // Set up listener for tracking added nodes in the editor.
        config.onEditorInsert(); // Invoke callback provided in the configuration.
      },
    })
    return options;
  },
  constants:{
    RTL_LANGUAGES: ['ar', 'he']
  },
  /**
   * Pre-populates the Froala editor with provided HTML data.
   * @param {String} data - The HTML content to be set in the editor.
   */
  prePopulateData: function(data) {
    if (this.editorInstance) {
      this.editorInstance.html.set(data);
    }
  }
}

// Default Froala editor options configuration
var FROALA_EDITOR_OPTIONS = {
  key: SEC_KEYS.froala,
  placeholderText: '',
  toolbarButtons: [],
  autofocus: true,
  quickInsertEnabled: false,
  richText: false,
  tabSpaces: 4,
  indentMargin: 16,
  attribution: false,
  height: 400,
  charCounterCount: false,
  direction: document.documentElement.getAttribute("dir") || 'auto',
  enter: FroalaEditor.ENTER_DIV,
  events: {
    'paste.before': function (original_event) {
      // Custom handling of paste events
      var textPlainData = original_event.clipboardData.getData('text/plain');
      try {
        // Parse plain text to HTML div elements with unique id
        var htmlText = parseTextToHTML(textPlainData);
        htmlText && this.html.insert(htmlText, true);
      } catch (error) { // Handle any parsing errors silently
      }
      return false; // Prevent the default paste behavior
    },
    // Custom handling for the copy and cut events to avoid the performance issues when handling with large amount of data
    'copy': function (event) {
      // Prevents the default copy behavior to allow custom handling
      event.preventDefault();
      event.stopPropagation();

      // Retrieves the selected text and copies it to the clipboard using a custom function
      copyToClipboard(this.selection.text());
    },
    'cut': function (e) {
      // Prevents the default cut behavior to allow custom handling
      e.preventDefault();
      e.stopPropagation();
      
      var selectedText = this.selection.text(); // Get the selected text
      if (selectedText) {
        // Insert a temporary span with a unique ID around the selected HTML to avoid removing all similar content
        var uniqueID = generateUUID();
        this.html.insert(`<span id="${uniqueID}">${getSelectedHTML.call(this)}</span>`, true);

        // Immediately remove the temporary span after insertion to effectively "cut" the selected content
        jQuery(`#${uniqueID}`).remove();

        copyToClipboard(selectedText); // Copy the selected text to the clipboard using the custom copy function
      }
    }
  }
};

function getSelectedHTML() {
  var selection = this.selection.get();
  if (selection && selection.rangeCount > 0) {
      var range = selection.getRangeAt(0);
      var div = document.createElement('div');
      div.appendChild(range.cloneContents());
      return div.innerHTML; // Get the selected HTML
  }
  return '';
}

function copyToClipboard(text) {
  if ('clipboard' in navigator) {
    navigator.clipboard.writeText(text);
  } else {
    var textArea = document.createElement('textarea');
    textArea.value = text;
    document.body.appendChild(textArea);
    textArea.select();
    try {
      document.execCommand('copy');
    } catch (err) {
      console.error('Fallback copy failed: ', err);
    } finally {
      document.body.removeChild(textArea);
    }
  }
}


/**
 * This function is executed once the Froala Editor is initialized & Sets up a MutationObserver to monitor the Froala Editor for new child nodes being added.
 * When a new DIV node is added, it assigns a unique ID and removes any default styles applied by the editor.
 * This ensures that each new node is trackable and maintains consistent styling.
 */
function listenToAddChildNodes() {
  var editableDiv = jQuery('.fr-wrapper .fr-element')[0]

  // Create a MutationObserver to watch for changes in the child nodes of the editableDiv
  var observer = new MutationObserver(function(mutations) {
    // Iterate over each mutation record
    mutations.forEach(function(mutation) {
      // Check if the mutation is related to child nodes being added
      if (mutation.type === 'childList' && mutation.addedNodes.length > 0) {
        mutation.addedNodes.forEach(function(node) {
          // Process only DIV elements that do not already have an ID
          if (node.nodeName === 'DIV' && !node.getAttribute('id')) {
            node.id = generateUUID();
            // when we do perform multi line indentation in Froala Editor, Editor appends the styles for indentation.
            // When the new node is added, the same style is appended to the new node by default, so need to remove it explicitly for all newly added elements
            if (node.hasAttribute('style')) {
              node.removeAttribute('style');
            }
            // Add a custom data attribute to mark the node as new
            node.setAttribute('data-new', 'true');
          }
        });
      }
    });
  });
  // Start observing the editableDiv for changes in its child nodes
  observer.observe(editableDiv, { childList: true });
}

function generateUUID() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, function(c) {
    var r = Math.random() * 16 | 0,
        v = c === 'x' ? r : (r & 0x3 | 0x8);
    return v.toString(16);
  });
}

/**
 * Converts a text representation of hierarchical data into HTML elements with appropriate indentation.
 * 
 * The function processes the input text by splitting it into lines and then further splits each line by tab characters.
 * The tabs are replaced with HTML non-breaking spaces (&nbsp;) to mimic indentation in the editor.
 * 
 * @example
 * 
 * // Example Input: 'category 1\n\tsubcategory 1\n\t\titem 1\n\t\titem 2\ncategory 2\n\tsubcategory 2\n\t\titem 3\n\t\titem 4\n'
 * 
 * // Example Output: 
 * '<div id=f613d1f9-6491-4676-81cf-308770e34c0f>category 1</div>
 * <div id=6e82ba77-60f5-44f9-99bc-1bf005dbb6c5>&nbsp; &nbsp; subcategory 1</div>
 * <div id=58543ac7-1209-427a-b6b7-69f814b0f4ed>&nbsp; &nbsp; &nbsp; &nbsp; item 1</div>
 * <div id=586ab278-cc75-410f-845d-80f600a320f1>&nbsp; &nbsp; &nbsp; &nbsp; item 2</div>
 * <div id=31d7ffd0-b664-4b25-b619-17a68578cc37>category 2</div>
 * <div id=5853bdd9-f3dc-4d4d-ac60-062f79722f6a>&nbsp; &nbsp; subcategory 2</div>
 * <div id=9cf4d564-c416-4e37-bedc-9d4fecfface5>&nbsp; &nbsp; &nbsp; &nbsp; item 3</div>
 * <div id=93582ee9-d5d3-459f-822f-8cb9a91f7e8c>&nbsp; &nbsp; &nbsp; &nbsp; item 4</div>'
 */

function parseTextToHTML(txt) {
  if (!txt) return;
  var output = ''; // Initialize an empty string to accumulate the HTML output
  // Split the input text by newline characters into an array of lines
  var textLinesArray = txt.split("\n");

  textLinesArray.forEach(function(currentLine) {
    currentLine = unescapeHtml(DOMPurify.sanitize(currentLine));
    if (currentLine === '') return; // Skip empty lines

    var lineOutput = ''; // Initialize an empty string for the current line's HTML output

    // Replace leading spaces: first, replace 3 followed by 4 spaces with 2 tabs; then replace 4 or 3 leading spaces with a single tab.
    currentLine = currentLine.replace(/^ {3} {4}/, '\t\t').replace(/^( {4}| {3})/g, '\t');

    var tabSplitParts = currentLine.split("\t"); // Split the current line by tab characters
    var isEnd = false; // Flag to indicate the end of tab processing
    var uniqueId = generateUUID(); // Generate a unique ID for the HTML div element

    // Process each part of the line split by tabs
    tabSplitParts.forEach(function(currentTabText) {
      if (isEnd) return; // Exit the loop if tab processing has ended
      
      // If the current part is empty (indicating a tab), add non-breaking spaces for indentation
      if (currentTabText === '' && !isEnd) {
        currentTabText += '&nbsp; &nbsp; ';
      } else {
        isEnd = true; // Set flag to true when actual text is encountered
      }
      lineOutput += currentTabText; // Append the processed text to the line output
    });

    lineOutput.trimEnd(); // Trim any trailing spaces from the line output
    output += `<div id=${uniqueId} data-new="true">${lineOutput}</div>`;
  });
  
  return output; // Return the complete HTML string
}