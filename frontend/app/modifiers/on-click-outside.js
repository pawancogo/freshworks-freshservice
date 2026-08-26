import Modifier from 'ember-modifier';
import { assert } from '@ember/debug';

/**
  * Modifier used to identify clicks outside the specific element.
  * Usually used for closing menu or dialog or a dropdown.
  *
  ** @param {boolean} shouldAttachEvent
  ** @defaultValue true
  *  If passed as false, the event will not be attached, rendering the modifier inactive.
  *
  ** @param {string} includeSelector
  *  includeSelector should be a document querySelector String.
  *  This is used to call the callback function if the user click this element.
  *  Generally when we wanted to have a callback for some elements inside the actual element for which the modifier is attached
  *
  *  @param {string} preventPropagation
  *  preventPropagation should be Boolean.
  *  This is used to stop event Propagation when the user click this element.
  *  Useful for dynamic elements inside the element which may not be present by the time document event is trigerred
  * To invoke, use as in the examples:-
  *
  * ```hbs
  * <div  {{on-click-outside [Component Function] }} > </div>
  * <div  {{on-click-outside [Component Function] shouldAttachEvent={{false}} }} > </div>
  * <div  {{on-click-outside [Component Function] includeSelector=".presentation-li" }} > </div>
  * ```
 */

export default class OnOutsideClickModifier extends Modifier {

  get shouldAttachEvent() {
    return this.args.named.shouldAttachEvent ?? true;
  }

  get callback() {
    return this.args.positional[0];
  }

  get includeSelector() {
    return this.args.named.includeSelector;
  }

  get preventPropagation() {
    return this.args.named.preventPropagation;
  }

  addEventListener() {
    document.addEventListener("click", this.handleClick.bind(this));
  }

  removeEventListener() {
    document.removeEventListener("click", this.handleClick.bind(this));
  }

  stopEventPropagation(){
    this.element.addEventListener("click",function(e){
        e.stopPropagation();
    })
  }

  handleClick(e) {
    if (!this.element?.contains(e.target)) {
      this.callback(e);
    }
    else if(this.includeSelector) {
      document.querySelectorAll(this.includeSelector).forEach(exclElem => {
        if(exclElem === e.target || exclElem.contains(e.target)) {
          this.callback(e);
          return;
        }
      })
    }
  }

  constructor(...args) {
    super(...args);
    assert(`callback function is missing. First param should be a function. Expected: {{on-click-outside [Function]}}. Got: {{on-click-outside ${typeof this.args.positional[0]}}}`,
      typeof this.args.positional[0] === 'function');
  }

  didReceiveArguments() {
    this.removeEventListener();
    this.shouldAttachEvent && this.addEventListener();
    if(this.preventPropagation){
        this.stopEventPropagation();
    }
  }

  willRemove() {
    this.removeEventListener();
  }
}
