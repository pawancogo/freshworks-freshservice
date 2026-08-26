import {
    create,
    text,
    collection,
    fillable,
    value,
    clickable,
    blurrable
} from 'ember-cli-page-object';

let container = '[data-test-id=textfeild-multiselect-container]';
let pill = '[data-test-id="textfeild-multiselect-pill"]';
let pillClose = '[data-test-id="textfeild-multiselect-pill-close"]';
let input = '.fs-multiple-option-input';

export default create({

    // text
    containerText   : text(container),

    // collection
    pill            : collection(pill),

    pillClose       : collection(pillClose),

    //fillable
    fillInInput     : fillable(input),

    // value
    value           : value(input),

    //Clickable
    editPill        : clickable(pill),

    removePill      : clickable(pillClose),

    // Selector
    inputEle        : input,

    //blur or focusout  
    blurInput     : blurrable(input),

    // Key
    backspaceKey    : "Backspace",

    enterKey        : "Enter",

    colonKey        : ";",

    commaKey        : ","

});
