import { TIME_ENTRY, TIME_ENTRY_WIDGET_ID } from 'freshservice/constants/widgets-sidebar/tickets/details';

const MSP_TIME_ENTRY = (moduleName) => {
    return {
        id: TIME_ENTRY,
        widgetId: TIME_ENTRY_WIDGET_ID,
        default: true,
        isAccordion: false,
        widgetClass: `${moduleName}-time-entries-icon ${moduleName}-quick-icon ${moduleName}-default-icon`,
        svgName: "scheduled",
        tooltipClass: "info-tooltip-container quick-action-tooltip",
        tooltipText: "fs.common.time_entries.title"
    };
}

const replaceWithMspTimeEntryWidget = (widgetsArray, module) => {
    // remove ITSM timeEntriesWidget from default widgets
		let allWidgets = widgetsArray.filter((widget) => widget.id !== TIME_ENTRY);
		
		// add MSP timeEntriesWidget to respective position
		const teWidget = MSP_TIME_ENTRY(module);
		allWidgets.splice(1, 0, teWidget);

		return allWidgets;
}

export { MSP_TIME_ENTRY, replaceWithMspTimeEntryWidget };
