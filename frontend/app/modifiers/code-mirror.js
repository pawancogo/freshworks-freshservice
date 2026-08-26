import Modifier from 'ember-modifier';
import { action } from '@ember/object';
import { debounce } from '@ember/runloop';
import { CODE_EDITOR_ALLOWED_OPTIONS } from 'freshservice/constants/portal-designer';

const DEFAULT_MODE = "text/html";
const DEBOUNCE_DELAY = 300; //ms

/**
 * @class A custom modifier class that initializes codemirror and updates its options
 * @param {HTMLElement} this.element HTML element on which the modifier has been used
 * @property {String} value Editor code
 * @property {boolean} fullscreen Indicate if the fullscreen option is enabled or not
 * @property {String} selectedPlaceholder Placeholder string that needs to be inserted in cursor/caret position
 * @property {function} onUpdate Callback function to be called when the editor code updates
 * @property {function} toggleFullScreen Function to be called to toggle fullscreen option
 * @property {Object | String} mode Editor mode say like hbs or html or css
 * @property {function} onPreview Callback to be called when used preview through editor shortcut
 * @property {function} onSave Callback to be called when used save through editor shortcut
 *
 */

export default class CodeMirrorModifier extends Modifier {
		//* Called for the first time
    didInstall() {
        this.setup();
    }

		//* Called when arguments updated
    didUpdateArguments() {
        if(this.args.named.selectedPlaceholder){
						//* if selected any placeholder insert that placeholder string in cursor/caret position
            this._editor.doc.replaceSelection(this.args.named.selectedPlaceholder);
            return;
        }
        this.updateOptions();
    }
    setup() {
        if (!this.element) { //*If modifer has no element to initialize code-mirror
            throw new Error("CodeMirror modifier has no element");
        }

        let editorOptions = {
            lineNumbers: true,
            matchBrackets: true,
            mode: this.args.named.mode || DEFAULT_MODE,
            styleActiveLine: true,
            theme: 'default',
            value: this.args.named.value || '',
            viewportMargin: Infinity,
            autoCloseBrackets: true,
            autoCloseTags: true,
            lineWrapping: false,
            matchTags: { bothTags: true },
            fullScreen: !!this.args.named.fullScreen,
            extraKeys: { //*Keyboard Shortcuts
                "Shift-Cmd-F": () => this._invokeIfDefined(this.args.named.toggleFullScreen),
                "Shift-Ctrl-F": () => this._invokeIfDefined(this.args.named.toggleFullScreen),
                "Esc": () => this._invokeIfDefined(this.args.named.toggleFullScreen),
								"Cmd-S": () => this._invokeIfDefined(this.args.named.onSave),
								"Ctrl-S": () => this._invokeIfDefined(this.args.named.onSave),
								"Shift-Cmd-P": () => this._invokeIfDefined(this.args.named.onPreview),
								"Shift-Ctrl-P": () => this._invokeIfDefined(this.args.named.onPreview)
            }
        }

        let editor = window.DesignerCodeEditor(this.element, editorOptions); //*Initializing the codemirror
        this._editor = editor;
        this._editor.on("change", this.debounceChanges);
    }

		_invokeIfDefined(action, ...args) {
			typeof action === "function" && action(...args);
		}

		//* pushes update to component after debouncing for 300 milliseconds
    @action
    debounceChanges() {
				debounce(this.onChange, {}, DEBOUNCE_DELAY);
    }

		@action
		onChange(){
			this._invokeIfDefined(this.args.named.onUpdate, this._editor.getValue());
		}

		//*All the changed arguments are updated in editor
    updateOptions() {
			CODE_EDITOR_ALLOWED_OPTIONS.forEach(option => {
            if (this.args.named[option] !== this._editor.options[option]) {
                this._editor.setOption(option, this.args.named[option]);
            }
        })
    }
}
