import TimeUtil from "freshservice/utils/time-util";
const API_LIST = {
    client: 'client.api/list',
    time_entry_add: 'time.api/add',
    time_entry_get: 'time.api/get',
    time_entry_update: 'time.api/update',
    time_entry_delete: 'time.api/delete',
    job: 'job.api/client',
    task: 'task.api/list',
    staff: 'staff.api/list',
    host: 'https://api.workflowmax.com',
    staff_job: 'job.api/staff',
    job_detail: 'job.api/get',
    job_add: 'job.api/add',
    add_task: 'job.api/task',
    job_assign: 'job.api/assign'
};

const DEFAULT_JOB_OPTN = {
    ID: '-1',
    Name: 'create new job'
};

const FORM_SCHEMA = {
    name: 'workflow-max',
    formOptions: { class: 'workflow-max-form-container' },
    fields: [{
        name: 'client',
        label: 'fs.integrations.time_entry_apps.client',
        placeholder: 'fs.integrations.time_entry_apps.client_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'UUID',
        optionLabelPath: 'Name',
        autocomplete: "off",
        getChoices: []
    },
    {
        name: 'staff',
        label: 'fs.integrations.time_entry_apps.staff',
        placeholder: 'fs.integrations.time_entry_apps.staff_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'UUID',
        optionLabelPath: 'Name',
        autocomplete: "off",
        getChoices: []
    },
    {
        name: 'job',
        label: 'fs.integrations.time_entry_apps.workflow.job',
        placeholder: 'fs.integrations.time_entry_apps.workflow.job_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'ID',
        optionLabelPath: 'Name',
        autocomplete: "off",
        loading: true,
        loadingMessage: 'test',
        getChoices: []
    },
    {
        name: 'task',
        label: 'fs.integrations.time_entry_apps.task',
        placeholder: 'fs.integrations.time_entry_apps.task_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'UUID',
        optionLabelPath: 'Name',
        autocomplete: "off",
        getChoices: []
    }, {
        name: 'jobName',
        label: 'fs.integrations.time_entry_apps.workflow.job_name',
        placeholder: 'fs.integrations.time_entry_apps.workflow.job_name_placeholder',
        inputType: 'text-field',
        editable: true,
        required: true,
        renderInPlace: true,
        hidden: true
    }, {
        name: 'jobDescription',
        label: 'fs.integrations.time_entry_apps.workflow.job_descrption',
        placeholder: 'fs.integrations.time_entry_apps.workflow.job_description_placeholder',
        inputType: 'textarea-field',
        editable: true,
        required: true,
        renderInPlace: true,
        hidden: true
    }]
};

const CREATE_TASK_PAYLOAD = (workFlowModel = {}) => (
    `<Task>
        <Job>${workFlowModel.job}</Job>
        <TaskUUID>${workFlowModel.task}</TaskUUID>
        <EstimatedMinutes>0</EstimatedMinutes>
    </Task>`
);

const CREATE_TIME_ENTRY_PAYLOAD = (workFlowModel = {}, timeEntryModel = {}, moment, newTask={},appInfo={}) => (`
    <Timesheet>
        <Job>${workFlowModel.job}</Job>
        <TaskUUID>${newTask?.UUID ?? workFlowModel.task}</TaskUUID>
        <StaffUUID>${workFlowModel.staff}</StaffUUID>
        <Date>${moment.moment(timeEntryModel.executedAt).format('YYYYMMDD')}</Date>
        <Minutes>${TimeUtil.convertStringToMinutes(timeEntryModel?.timeSpent ?? timeEntryModel?.time_spent, moment)}</Minutes>
        <Note><![CDATA[${appInfo?.configs?.workflow_max_note??''} ${timeEntryModel?.note??''}]]></Note>
        <Billable>${timeEntryModel.billable}</Billable>
    </Timesheet>`
);

const UPDATE_TIME_ENTRY_PAYLOAD = (workFlowModel = {}, timeEntryModel = {}, moment,appInfo={}) => (`
    <Timesheet>
        <UUID>${workFlowModel.UUID}</UUID>
        <Job>${workFlowModel?.Job?.ID}</Job>'
        <TaskUUID>${workFlowModel?.Task?.UUID}</TaskUUID>
        <StaffUUID>${workFlowModel?.Staff?.UUID}</StaffUUID>
        <Date>${moment.moment(timeEntryModel.executedAt).format('YYYYMMDD')}</Date>
        <Minutes>${TimeUtil.convertStringToMinutes(timeEntryModel?.timeSpent ?? timeEntryModel?.time_spent, moment)}</Minutes>
        <Note><![CDATA[${appInfo?.configs?.workflow_max_note??''} ${timeEntryModel?.note??''}]]></Note>
        <Billable>${timeEntryModel.billable}</Billable>
    </Timesheet>`
);

const CREATE_NEW_JOB_PAYLOAD = (workflowModel = {}, moment) => (`
    <Job>
        <Name>${workflowModel.jobName}</Name>
        <Description>${workflowModel.jobDescription}</Description>
        <StartDate>${moment.moment().format('YYYYMMDD')}</StartDate> 
        <DueDate>${moment.moment().format('YYYYMMDD')}</DueDate>
        <ClientUUID>${workflowModel.client}</ClientUUID>
    </Job>`
);

const ASSIGN_JOB = (workflowModel = {}, job) => (`
    <Job>
        <ID>${job.ID}</ID>
        <add uuid="${workflowModel.staff}"/>
    </Job>
    `);

export {
    FORM_SCHEMA,
    API_LIST,
    DEFAULT_JOB_OPTN,
    CREATE_TASK_PAYLOAD,
    CREATE_TIME_ENTRY_PAYLOAD,
    UPDATE_TIME_ENTRY_PAYLOAD,
    CREATE_NEW_JOB_PAYLOAD,
    ASSIGN_JOB
}