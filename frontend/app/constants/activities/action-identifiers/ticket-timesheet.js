const ticketTimesheetActionLiteral = function(timesheet) {
    if (timesheet.new_sheet) {
        this.translationKey.push("new");
    }
    else {
        if (timesheet.timer_running) {
            this.translationKey.push("timer_started");
        }
        else {
            this.translationKey.push("timer_stopped");
        }
    }
}

export default ticketTimesheetActionLiteral;
