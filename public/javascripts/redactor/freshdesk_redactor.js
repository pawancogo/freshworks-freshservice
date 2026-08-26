// File to make the single point of initialization of redactor editor.
// Please make sure you add further initializations through the same function.

function invokeRedactor(element_id, type, attr) {
    element_id = (attr === "class" ? "." : "#") + element_id;

    var imageUploadUrl = "/tickets_uploaded_images";
    var clipboardImageUploadUrl = "/tickets_uploaded_images/create_file";

    // type == ('cnt-reply' | 'canned-respones')
    var execCommandCallback = function (obj, command) {
        if (typeof (TICKET_DETAILS_DATA) != "undefined") {
            if (typeof (TICKET_DETAILS_DATA["draft"]["clearingDraft"]) == "undefined" || !TICKET_DETAILS_DATA["draft"]["clearingDraft"]) {
                TICKET_DETAILS_DATA["draft"]["hasChanged"] = true;
            } else {
                TICKET_DETAILS_DATA["draft"]["clearingDraft"] = false;
            }
        } else {
            isDirty = true;
        }
    };

    // type == ('cnt-reply' | 'canned-respones')
    var keyupCallback = function (obj, event) {
        if (typeof (TICKET_DETAILS_DATA) != "undefined") {
            if (typeof (TICKET_DETAILS_DATA["draft"]["clearingDraft"]) == "undefined" || !TICKET_DETAILS_DATA["draft"]["clearingDraft"]) {
                isDirty = true;
                TICKET_DETAILS_DATA["draft"]["hasChanged"] = true;
            } else {
                TICKET_DETAILS_DATA["draft"]["clearingDraft"] = false;
            }
        } else {
            isDirty = true;
        }
    };

    // xss handling
    var handleXssCallback = function (obj, event) {
        // override syncCode - To purify on sync (by triggering Textarea $el change)
        obj.syncCode = function() {
            obj.$el.val(obj.$editor.html()).trigger('change');
        };
        // Textarea $el change listener to purify input
        obj.$el.on('change', function() {
            obj.$el.val(DOMPurify.sanitize(jQuery(this).val().replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>')));
        });
    };
    
    //Default TAB behaviour handling
    var handleTabKeyPress = function(redactorObj, event){
        var key = event.key;
        if(!event.shiftKey && key==='Tab'){
            /**
             * Currently indent on TAB key press is not supported in our redactor,
             * but it still prevents default focus behaviour on TAB press.
             * So the below overrides the `preventDefault` method of the event object
             * This effectively disables any call to `event.preventDefault()`
             * for the Tab key, allowing the default browser behavior to occur.
             * This doesn't affect shift+TAB as outdent is still supported in our redactor,
             * as it can be used after ordered /unordered lists.
             */
            event.preventDefault = function(){
                //Do nothing
                return;
            }
        }
    };

    //Adding aria-labelledby attribute to the editor
    var handleAriaLabelCallback = function(redactorObj){
        jQuery(redactorObj.$editor).attr('aria-labelledby', 'label_for_'+element_id);
    };

    switch (type) {
        case 'ticket':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'pcr-note':
          jQuery(element_id).redactor({
              focus                 : false,
              convertDivs           : false,
              observeImages         : true,
              autoresize            : false,
              setFontSettings       : true,
              allowTagsInCodeSnippet: true,
              imageUpload           : imageUploadUrl,
              clipboardImageUpload  : clipboardImageUploadUrl,
              buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 'fontcolor', 'backcolor', '|', 'link', 'image']
          });
          break;
        case 'portal-change':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat'],
                keydownCallback       : handleTabKeyPress,
                callback              : handleAriaLabelCallback
            });
            break;
        case 'opt-ind-out':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'announcement':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : false,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'template':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'forum':
            jQuery(element_id).redactor({
                autoresize            : false,
                convertDivs           : false,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'video']
            });
            break;
        case 'cnt-reply':
            jQuery(element_id).redactor({
                focus                 : true,
                convertDivs           : false,
                autoresize            : false,
                observeImages         : true,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat'],
                execCommandCallback   : execCommandCallback,
                keyupCallback         : keyupCallback
            });
        case 'cnt-fwd':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : "/tickets_uploaded_images",
                clipboardImageUpload  : "/tickets_uploaded_images/create_file",
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'wf-cnt-fwd':
            jQuery(element_id).redactor({
                focus                 : false,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : "/tickets_uploaded_images",
                clipboardImageUpload  : "/tickets_uploaded_images/create_file",
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat', 'html'],
                callback              : handleXssCallback
            });
            break;
        case 'cnt-note':
            jQuery(element_id).redactor({
                focus                 : true,
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat']
            });
            break;
        case 'canned-respones':
            jQuery(element_id).redactor({
                focus                 : true,
                convertDivs           : false,
                autoresize            : false,
                observeImages         : true,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 'fontcolor', 'backcolor', '|', 'link', 'image', 'removeFormat'],
                execCommandCallback   : execCommandCallback,
                keyupCallback         : keyupCallback
            });
            break;
        case 'signature':
            jQuery(element_id).redactor({
                focus      : false,
                convertDivs: false,
                autoresize : false,
                buttons    : ['bold', 'italic', 'underline', '|', 'image', '|', 'fontcolor', 'backcolor', '|', 'link', 'removeFormat']
            });
            break;
        case 'analysis':
            jQuery(element_id).redactor({
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : false,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image']
            });
            break;
        case 'portal-change-analysis':
            jQuery(element_id).redactor({
                convertDivs           : false,
                observeImages         : true,
                autoresize            : false,
                imageUpload           : imageUploadUrl,
                clipboardImageUpload  : clipboardImageUploadUrl,
                setFontSettings       : false,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'image'],
                keydownCallback       : handleTabKeyPress,
                callback              : handleAriaLabelCallback
            });
            break;
        case 'ticket-sidePanel':
            jQuery(element_id).redactor({
                convertDivs     : false,
                autoresize      : false,
                setFontSettings : false,
                wrapFontSettings: Helpdesk.settings,
                buttons         : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|']
            });
            break;
        case 'task':
            jQuery(element_id).redactor({
                focus                 : true,
                allEmptyHtml          : "",
                convertDivs           : false,
                autoresize            : false,
                setFontSettings       : true,
                wrapFontSettings      : Helpdesk.settings,
                allowTagsInCodeSnippet: true,
                buttons               : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link', 'removeFormat']
            });
            break;

        case 'content':
            jQuery(element_id).redactor({
                autoresize: false,
                tabindex: 2,
                convertDivs: false,
                allowTagsInCodeSnippet: true,
                buttons: ['formatting', 'bold', 'italic', 'underline', 'fontcolor',  '|', 'alignleft', 'aligncenter', 'alignright', 'justify', 
                  '|', 'unorderedlist', 'orderedlist', '|', 'link', '|', 'horizontalrule' ]
            });
            break;
        case 'dynamic-form-rich-text':
            jQuery(element_id).redactor({
                focus                 : false,
                buttons               : ['formatting', '|', 'bold', 'italic', 'underline', 'deleted', '|', 
                                        'fontcolor', 'backcolor', '|', 'alignleft', 'aligncenter', 'alignright', 'justify', '|',
                                        'unorderedlist', 'orderedlist', 'outdent', 'indent', '|', 
                                        'link', 'image', 'table', 'horizontalrule', '|', 'html', 'removeFormat'],
                /* Callback executed after redactor initialization to set up placeholder functionality :
                 Used in dynamic form builders (e.g., service catalog, custom forms) where rich text fields transfers
                 the placeholder attribute from the original textarea element to the redactor's content editor */
                callback: function(redactorObj) {
                    var $editor = redactorObj.$editor;
                    var placeholderText = jQuery(element_id).attr('placeholder');
                    $editor.attr('data-placeholder', placeholderText);
                    $editor.addClass('redactor-placeholder');
                },
            });
            break;
        default:
            jQuery(element_id).redactor({
                convertDivs     : false,
                autoresize      : false,
                setFontSettings : true,
                wrapFontSettings: Helpdesk.settings,
                buttons         : ['bold', 'italic', 'underline', '|', 'unorderedlist', 'orderedlist', '|', 'fontcolor', 'backcolor', '|', 'link']
            });
    }
}

