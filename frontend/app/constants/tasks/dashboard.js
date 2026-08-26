
const TASK_DASHBOARD_FILTER_MAP = {
    //  Due Today
    1: '2',
    //  Overdue
    2: '1',
    //  Upcoming
    3: '5'
};

const COMPLETED_STATUS_QUERY = {
    value: '3', condition: 'status', operator: 'is_in', type: 'default'
};

const DUE_DATE_QUERY = {
    condition: 'due_date', operator: 'due_by_op', type: 'default'
}

export { TASK_DASHBOARD_FILTER_MAP, DUE_DATE_QUERY, COMPLETED_STATUS_QUERY }