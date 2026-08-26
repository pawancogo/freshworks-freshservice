/*jslint browser: true */
/*jslint devel: true */
/*jslint nomen: true */

/*global Mousetrap, Fjax, TICKET_DETAILS_DATA, closeCurrentTicket, Shortcuts,
        add_watcher, jQuery, helpdesk_submit, _preventDefault*/

(function ($) {
    'use strict';
    
    var _selectedListItemClass = 'sc-item-selected',
        // Prevent Browser Default Behaviour
        _preventDefault = function (ev) {
            if (ev.preventDefault) {
                ev.preventDefault();
            }
            // for IE 8 & below
            ev.returnValue = false;
        },
        overrideMozQuickSearch = function (ev) {
            var tagName = document.activeElement.tagName,
                isContentEditable = document.activeElement.isContentEditable,
                editableElm = ['INPUT', 'SELECT', 'TEXTAREA'];

            if (ev.which === 0 || editableElm.indexOf(tagName) != -1 || isContentEditable) {
                // Dont prevent (up,down,left,right) keys default
                return;
            } else if (!ev.metaKey) { // Dont prevent mozilla default Shortcuts
                ev.preventDefault();
            }
        },
        // Prevent key action from multiple times firing with interval of 1 second
        //@return Boolean
        preventMultiple = function (el) {
            var stopFire = $(el).data('prevent-event-fire');
            if (stopFire) {
                return stopFire;
            } else {
                $(el).data('prevent-event-fire', true);
                setTimeout(function () { $(el).data('prevent-event-fire', false); }, 1000);
                return stopFire;
            }
        },
        _highlightElement = function (el) {
            // Hack for IE 8 && below version
            if (($.browser.msie) && (parseInt($.browser.version, 10) < 9)) {
                $(el).css('background-color', '#ffffff');
            }

            $(el).effect('highlight', {color: '#333333', easing: 'easeOutQuad'}, 800);
            setTimeout(function () { $(el).removeAttr('style'); }, 850);
        },
        tooltipForUnbindedElement = function(){
            $(this).each(function(){
                if($(this).hasClass('tooltip'))
                    setShortcutTooltip(this,$(this).data('hotkey'));
            })
        },
        setShortcutTooltip = function (el, bindedKey) {
            if(!jQuery(el).hasClass('menu-tab')){
            var _key = bindedKey.replace(/\s/, ' then '),
                _elmTitle = el.title || $(el).data('original-title');
                if(!$(el).data('real-title')){
                    $(el).data('real-title', _elmTitle)
                        .attr('title', _elmTitle + ' ( ' + _key + ' )');
                }
            }
        },
        // This will bind keys for elements which has attribute 'data-keybinding'
        doKeyBindingfor = function () {
            $(this).each(function (i, el) {
                var keys = $(el).data('keybinding'),
                    bindedKey = (typeof keys === 'number') ? keys.toString() : keys,
                    elmType = el.type || el.nodeName,
                    _event = (elmType === 'text') ? 'focus' : 'click',
                    highlight = $(el).data('highlight');

                Mousetrap.bind(bindedKey, function (e) {

                    var isDisabled = el.hasAttribute('disabled') || $(el).hasClass('disabled');
                    _preventDefault(e);

                    if (!isDisabled && !preventMultiple(el)) {
                        if (highlight) { _highlightElement(el); }
                        
                        canTrigger() && el[_event]();
                    }
                });

                if ($(el).hasClass('tooltip')) { setShortcutTooltip(el, bindedKey); }
            });
        },
        /**
         * Ember fix :: 
         * - There appears to be a default behavior with ember-power-select (basic variant without search input)
        *    where typing first letters actually filter out choices and select one. 
        * - This unintentionally triggers global app shortcuts (causing sudden unexpected re-directions of pages),
         *   only for certain key combinations, since there is no real input field unlike search input.
         * - This method will act as an additional check, before actually invoking the global shortcuts.
         */
        canTrigger = function () {
            var invalid = document.activeElement.classList.contains('ember-power-select-trigger');
            return !invalid;
        },
        // -----------  Global Shortcuts  ----------------
        shortcutHelp = function (ev) {
            _preventDefault(ev);
            // check if any modal has opened 
            if($('.modal:visible').length == 0 || $('.modal:visible').attr('id') == 'help_chart'){
                // close qtip if any opened on viewing help chart
                // work around need to fix properly
                $('.qtip:visible').qtip('hide');

                var isVisible = $('#help_chart').is(':visible'),
                    _selector = isVisible ? '#help_chart button.close' : '#shortcut_help_chart';

                $(_selector).trigger('click');
            }
        },
        save = function (ev) {
            _preventDefault(ev);
            var currentActiveForm = $('body').data('current-active-form');

            if (currentActiveForm) {
                $(currentActiveForm).trigger('submit');
                $('body').removeData('current-active-form');
            }

            return;
        },
        cancel = function (ev) {
            // bindGlobal('esc') runs cancel even inside TinyMCE; the fallback else branch blurs
            // activeElement on keydown and breaks TinyMCE's keyup-based dialog close.
            // TinyMCE 8.x (Oxide): open dialogs render as .tox-dialog-wrap > .tox-dialog[role="dialog"], menu.tox-menu.
            if ($('.tox-dialog-wrap:visible, .tox-dialog[role="dialog"]:visible, .tox-menu:visible').length) {
                Mousetrap.unpause();
                return;
            }
            
            if($(".request_panel .dropdown-menu:visible").get(0)){
                var id = getConversationId();
                $('#' + id + ' .dialog-btn').trigger("click");
                $('#' + id + ' .dialog-btn').blur();
            }else if($('.modal:visible').get(0)){

                // IDs of modal dialogs that should not auto-dismiss on ESC key
                var autoDismissExclusions = ['account-restricted-modal', 'ember-migration-module-lets-explore-modal'];

                if(autoDismissExclusions.indexOf($('.modal:visible').attr('id')) < 0) {
                    $('.modal:visible').modal('hide');
                }
            }else if($('#redactor_modal:visible').get(0)){
                $('#redactor_modal').modal('hide');
                $('redactor_modal_overlay').hide();
            }else if($('#new_watcher_page:visible').get(0)){ 
                 $(".watcher-close").trigger('click');
            }else if($('.blockUI:visible').get(0)){ 
            }else if($('#collab-sidebar:visible').hasClass('expand')){ // skip auto closing team huddle panel on ESC key
            }else{ 
                $(".watcher-close").trigger('click');    
                document.getElementById('header_search').value = '';
                document.activeElement.blur();
                $('.qtip:visible').qtip('hide');
                $('.cancel_btn:visible').trigger('click');
                $('.twipsy:visible').trigger('hide');
                $('#help_chart').modal('hide');
            }
            Mousetrap.unpause();
        },
        // ------------  Ticket List  ----------------------
        showSelectedTicket = function (ev) {
            // The event has to be passed up to show burger menu
            //_preventDefault(ev);
            
            // Handle Kyeboard Shortcut only if the focus is on body
            if (ev.target.tagName.toLowerCase() === "body") {
                var ticketSubject = $('.' + _selectedListItemClass + ' .ticket_subject a').get(0);
                if (ticketSubject)
                    ticketSubject.click();
            }
        },
        toggleTicketDescription = function (ev) {
            _preventDefault(ev);
            $("#ticket-list tr").removeClass("hovered");
            if ($('#ui-tooltip-' + $('.' + _selectedListItemClass).data('ticket')).is(':visible')) {
                $('.' + _selectedListItemClass + ' .ticket_subject').find('.ticket-description-tip').qtip('hide');
            } else {
                $('.' + _selectedListItemClass + ' .ticket_subject').find('a').first().trigger('mouseover');
            }

            autoScroll($('.' + _selectedListItemClass));
        },
        toggle_tkt_list_view =  function(){
            var nextView = $("#ticket_switch_icons span.selected").next().length ? $("#ticket_switch_icons span.selected").next() : $("#ticket_switch_icons span").first();
            jQuery("#ticket_switch_icons span").removeClass("selected");
            nextView.addClass("selected");
            toggleTicketViews(nextView.data("view"));
        },
        selectTicket = function () {
            $('tr.' + _selectedListItemClass + ' input.selector').trigger('click').trigger('change');
        },
        initScrollTo = function (el) {
            $(document).scrollTop(el.offset().top);
            //$.scrollTo(el).scrollTo.window().queue([]).stop();
        },
        autoScroll = function (el, percentToScroll) {
            var docTop = $(document).scrollTop(),
                itemSltrTop = el.offset().top,
                itemSltrBotm = itemSltrTop + el.height(),
                frame = $(window).height() + docTop,
                percent = percentToScroll || 50,
                scrollTo = Math.floor($(window).height() * percent / 100);

            if (itemSltrBotm <= docTop || itemSltrTop >= frame) {
                initScrollTo(el);
            } else if (itemSltrBotm >= frame) {
                $(document).scrollTop((docTop + scrollTo));
            } else if (itemSltrTop <= docTop) {
                $(document).scrollTop((docTop - scrollTo));
            }
        },
        selectedTicketReply = function(ev,key) {
            var href = $('.' + _selectedListItemClass + ' .ticket_subject a').attr('href');
                href += "#"+key;
            $('.' + _selectedListItemClass + ' .ticket_subject a').attr('href', href);
            showSelectedTicket(ev);
        },        
        // ----------  Ticket Detail view  -------------
        toggleWatcher = function (ev) {
            _preventDefault(ev);
            var $el = $('#watcher_toggle'),
                watching = $el.data('watching'),
                ticket_id = TICKET_DETAILS_DATA.displayId,
                cur_user = $el.data('currentuserid');

            if (watching) {
                $('[data-user-id="'+ cur_user +'"].unwatch').trigger('click');
            } else {
                $('#ids').select2('val', cur_user);
                add_watcher(null,true);
            }

            _highlightElement($el.data('watching', !watching));
        },
        ticketProperties = function () {
             $('#TicketPropertiesFields select:first').select2('open');
        },
        closeTicket = function (ev, key) {
           if($('#close_ticket_btn').is(':visible'))
           {
            _preventDefault(ev);
            var closeBtn = document.getElementById('close_ticket_btn'),
                silent_close = (key === 'silent_close');

            if (!closeBtn.disabled)  _highlightElement(closeBtn);

            if (Fjax.current_page === 'ticket_list' && closeBtn && !closeBtn.disabled) {
                helpdesk_submit('/helpdesk/tickets/multiple/close_multiple',
                    'put', [{ name: 'disable_notification',
                                value: silent_close
                            }]);
            } else if (Fjax.current_page === 'ticket_detail' && closeBtn) {
                closeCurrentTicket({shiftKey: silent_close});
            }
            }
        },
        expand = function () {
            $('#show_more:visible').trigger('click');
        },
        ticketStatusDialog = function(){
            if(!$('.blockUI:visible').get(0)){
                var id = getConversationId();
                $('#' + id + ' .dialog-btn').trigger("click");
            }
        },
        selectWatcher = function(ev){
            _preventDefault(ev);
            $("#watcher_toggle a").trigger('click');
            $("#addwatcher .select2-search-field input").focus();
        },
        toggleCollab = function() {
           $("#collab-btn").trigger("click");
        },
        getConversationId = function(){
            return $('.conversation_thread form:visible').attr('id');
        },
        saveAndPreview = function(ev,key){
            var value = (key == "save_cuctomization") ? 'save_button' : 'preview_button'
            $('input[name="'+ value +'"]:visible')[0].click();
        },
        KB = {
            global        : {
                help                : shortcutHelp,
                save                : save,
                cancel              : cancel,
                status_dialog       : ticketStatusDialog,
                save_cuctomization  : saveAndPreview
            },
            ticket_list   : {
                ticket_show         : showSelectedTicket,
                select              : selectTicket,
                show_description    : toggleTicketDescription,
                toggle_list_view    : toggle_tkt_list_view,
                close               : closeTicket,
                silent_close        : closeTicket,
                reply               : selectedTicketReply,
                forward             : selectedTicketReply,
                add_note            : selectedTicketReply,
                add_task            : selectedTicketReply
            },
            problem_list   : {
                ticket_show         : showSelectedTicket,
                select              : selectTicket,
                toggle_list_view    : toggle_tkt_list_view,
                close               : closeTicket,
                silent_close        : closeTicket,
                add_note            : selectedTicketReply,
                add_task            : selectedTicketReply
            },
            change_list   : {
                ticket_show         : showSelectedTicket,
                select              : selectTicket,
                toggle_list_view    : toggle_tkt_list_view,
                close               : closeTicket,
                silent_close        : closeTicket,
                add_note            : selectedTicketReply,
                add_task            : selectedTicketReply
            },
            release_list   : {
                ticket_show         : showSelectedTicket,
                select              : selectTicket,
                toggle_list_view    : toggle_tkt_list_view,
                close               : closeTicket,
                silent_close        : closeTicket,
                add_note            : selectedTicketReply,
                add_task            : selectedTicketReply
            },
            ticket_detail : {
                toggle_watcher      : toggleWatcher,
                properties          : ticketProperties,
                close               : closeTicket,
                silent_close        : closeTicket,
                expand              : expand,
                select_watcher      : selectWatcher,
                collaboration       : toggleCollab
            },
            problem_detail : {
                properties          : ticketProperties,
                close               : closeTicket,
                silent_close        : closeTicket
            },
            portal_customizations : {
                preview             : saveAndPreview
            }
        },
        // Take care of binding all namespaced callback functions of KB object
        bindKeys = function (namespace, isGlobal) {
            isGlobal = isGlobal || false;
            $.each(KB[namespace], function (key) {
                var _method = (isGlobal && key !== 'help') ? 'bindGlobal' : 'bind';
                Mousetrap[_method](Shortcuts[namespace][key], function (ev) { KB[namespace][key](ev, key); });
            });
        },
        dispatcher = function () {
            bindKeys('global', true);
            if (Fjax.current_page !== null && KB[Fjax.current_page]) {
                bindKeys(Fjax.current_page);
            }
        }

        var KeyboardShortcuts = function(shortcuts_data){

            var $self = this;

            $self.reset();

            // Delegating keyboard shortcuts and view level cleanup
            $('body')
                .addClass('shortcuts-active')
                .on('focusin.keyboard_shortcuts', 'form', function (e) {
                    // Get current active form
                    $('body').data('current-active-form', this);
                })
                .on('change.keyboard_shortcuts', function (e) {
                    // Hide twipsy on body change
                    $('.twipsy:visible').hide();
                })
                .on('shown.keyboard_shortcuts hidden.keyboard_shortcuts', '.modal', function (e) {
                    // Pause / resume keyboard shortcut on help chart toggle
                    var _switch = (e.type === 'shown') ? 'pause' : 'unpause';
                    Mousetrap[_switch]();
                    $('#ticket-list, #problem-list, #change-list, #release-list').menuSelector(_switch)
                });
            
            // Binding keyboard reset for pjax
            $(document)
                .on('pjax:complete.keyboard_shortcuts', function() { $(document).off("keydown.menuSelector"); $self.reset();})
            
            // To prevent Mozilla's "search for text when i start typing" pref option
            // if ($.browser.mozilla) {
            //     $('body').on('keypress.moz', overrideMozQuickSearch)
            // }
        }

        KeyboardShortcuts.prototype = {
            constructor: KeyboardShortcuts,
            reset: function(){
                // Reset existing shortcuts
                Mousetrap.reset();

                // Dispatch shortcut events of current page to the event binder (bindKeys)
                // can also define event bind type (global/single)
                dispatcher();

                // Bind event for elements which has attr ['data-keybinding']
                $('[data-keybinding]').livequery('[data-keybinding]', doKeyBindingfor);

                //Bind shortcut key for un-keybinding tooltip
                $('[data-hotkey]').livequery('[data-hotkey]', tooltipForUnbindedElement);

                $('#ticket-list, #problem-list, #change-list, #release-list').menuSelector({
                        activeClass: 'sc-item-selected',
                        onHoverActive:false,
                        scrollInDocument:true,
                        additionUpKeys:75, // key k : 75
                        additionDownKeys:74 // key j : 74
                })
            },
            destroy: function(){
                Mousetrap.reset();

                $('[data-keybinding]').expire('[data-keybinding]');

                $('body')
                    .off('.keyboard_shortcuts')
                    .removeClass('shortcuts-active');

                $(document)
                    .off('pjax:complete.keyboard_shortcuts');

                //Remove all shortcut key hint from tooltip
                this.resetShortcutTooltip();

                $('#ticket-list, #problem-list, #change-list, #release-list').menuSelector('destroy');
            },
            setListItemCursor: function(class_name) {
                $('#ticket-list, #problem-list, #change-list, #release-list').menuSelector('reset');
                if(!$('.' + _selectedListItemClass).get(0))
                    $(class_name).first().addClass(_selectedListItemClass);
            },
            resetShortcutTooltip: function () {
                $('[data-keybinding],[data-hotkey]').each(function(){
                    if($(this).hasClass('tooltip'))
                        $(this).attr('title', $(this).data('real-title')).removeData('real-title');
                });
            }
        };

    $(document)
        .on("shortcuts:invoke", function(ev){
            // Pass params through ev when invoking from any page
            ev.shortcuts_data = ev.shortcuts_data || {};

            window.shortcuts = new KeyboardShortcuts(ev.shortcuts_data);
        })
        .on("shortcuts:destroy", function(ev){
            if(window.shortcuts || window.shortcuts != null){
                // Call the destroy hook for shortcuts
                window.shortcuts.destroy();

                // Remove traces of shortcuts
                window.shortcuts = null
            }
        })        
        .ready(function(){ 
        	$(document).trigger("shortcuts:invoke"); 
        });

}(jQuery));
