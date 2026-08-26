window.FilterUtils = (function ($) {
    'use strict';
    const getPerformerBasedEventFilterOptions = (performer) => {
        const performerEventMap = {
            [window.WORKFLOW_FILTER.SYS_EVENT_PERFORMER_ID]: 'system_events',
            default: 'events'
        },
        key = performerEventMap[performer] || performerEventMap['default'];
        
        return $.extend(true, [], window.workflowPristineData[key]);
    }
    
    const getEventFilterOptions = function (filter, _globals) {
        if (_globals.module !== 'ticket' && window.workflowPristineData.system_events) {
            const eventOptions = $.extend(true, [], _globals.events.concat(_globals.system_events));
            return { options: eventOptions, hash: filter.addToHash(eventOptions) };
        }
        return { options: _globals.events, hash: filter.addToHash(_globals.events) };
    }

    const getHashObject = function (filter) {
        if(filter.module === 'ticket' &&filter.editdata && window.erSystemEventsEnabled) {
            var performerType = filter.editdata.performer && filter.editdata.performer.type;
            return filter.addToHash(FilterUtils.getPerformerBasedEventFilterOptions(performerType));
        } 
        return filter.store.event.hash;
    }
    
    const updatePerformerBasedEventFilterOptions = function (filter, currPerformer) {
        if (!(filter.module === 'ticket' && window.erSystemEventsEnabled)) {
           return $.extend([], filter.store[filter.ruletype]['options']);
        };

        currPerformer = currPerformer || $('#event_performed_on').val();
        const filterOptions = getPerformerBasedEventFilterOptions(currPerformer);
        filter.store.event.options = filterOptions;
        filter.store.event.hash = filter.addToHash(filterOptions);
        return filterOptions;
    }
    
    const setPerformerBasedEventFilterOptions = function (filter, currPerformer) {
        if (!(filter.module === 'ticket' && window.erSystemEventsEnabled)) return;

        const systemEventPerformerID = window.WORKFLOW_FILTER.SYS_EVENT_PERFORMER_ID,
             hasPrevPerformer = !!filter.prevPerformerValue,
             prevOrCurrIsSystemEvent = filter.prevPerformerValue === systemEventPerformerID || currPerformer === systemEventPerformerID;
        if (hasPrevPerformer && prevOrCurrIsSystemEvent) {
                $('.rules .filter-wrapper.event').has('.filter-selected[data-type="name"]').find(filter.filter_delete).trigger('click');
                $('.rules .filter-wrapper').remove();
                $('.x_close').trigger('click');
                filter.attachFilter();
        }
        if (!hasPrevPerformer) {
            updatePerformerBasedEventFilterOptions(filter, currPerformer);
        }
        filter.prevPerformerValue = currPerformer;
    }

    const toggleEventFilterOptions = function (dropdown) {
        if (!(workflowModal.module !== 'ticket' && workflowModal.ruletype === 'event' && 
            window.workflowPristineData.system_events && dropdown)) return;

        let dropdownDataType = dropdown.attr('data-type');
        const $ruleContainer = $('.workflow-form .rules');
        if (dropdownDataType !== 'name') {
            dropdown = $ruleContainer.find('.filter.cond-rule-filter.active .filter-dropdown ul');
            dropdownDataType = dropdown.data('type');
        }
        if (dropdownDataType !== 'name') return;

        const selectedEventOption = $ruleContainer.find('.filter-selected[data-type=name] input[type=hidden][name=name]').val(),
            { events, system_events: systemEvents } = window.workflowPristineData;
            
        const toggleOptions = (showList, hideList=[]) => {
                showList.forEach(option => dropdown.find('li[name='+option.name+']').removeClass('hide'));
                hideList.forEach(option => dropdown.find('li[name='+option.name+']').addClass('hide'));
            }

        if (!selectedEventOption) {
            toggleOptions(events.concat(systemEvents));
        } else if (systemEvents.find(event => event.name === selectedEventOption)) {
            toggleOptions(systemEvents, events);
        } else {
            toggleOptions(events, systemEvents);
        }
    }

    return {
        getPerformerBasedEventFilterOptions,
        getEventFilterOptions,
        getHashObject,
        setPerformerBasedEventFilterOptions,
        updatePerformerBasedEventFilterOptions,
        toggleEventFilterOptions
    };
})(jQuery);