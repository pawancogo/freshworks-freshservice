import { action } from '@ember/object';
import moment from 'moment';


import {
	MANAGE_ASSIGNMENT,
	ENTITY_TYPE,
	FILTER_OPERATORS,
	UNRESOLVED_STATUS_ID,
	DATE_FORMAT,
	END_DATE_STATUS
} from 'freshservice/constants/workload';

export default class WorkloadAssignment {
	id = null;
	entityId = null;
	type = null;
	entityName = null;
	humanDisplayId = null;
	title = null;
	plannedStartDate = null;
	plannedEndDate = null;
	plannedEffort = null;
	dateFormat = DATE_FORMAT.MANAGE_ASSIGNMENT_CARD;
	displayId = null;
	isEditable = null;
	effortPerDay = null;
	statusCategory = null;
	status = null;
	priority = null;
	dueBy = null;
	createdAt = null;
	updatedAt = null;
	workspaceId = null;
	hasDeletedStatus = null;

	constructor(obj) {
		this.id = obj.id;
		this.entityName = obj.entityName;
		this.humanDisplayId = obj.humanDisplayId;
		this.title = obj.title;
		this.type = obj.entityName;
		this.plannedStartDate = obj.plannedStartDate && moment(obj.plannedStartDate).locale('en').format(this.dateFormat);
		this.plannedEndDate = obj.plannedEndDate && moment(obj.plannedEndDate).locale('en').format(this.dateFormat);
		this.plannedEffort = obj.plannedEffort;
		this.displayId = obj.displayId;
		this.isEditable = obj.isEditable;
		this.effortPerDay = obj.effortPerDay;
		this.createdAt = obj.createdAt;
		this.updatedAt = obj.updatedAt;
		this.statusCategory = obj.statusCategory;
		this.status = obj.status;
		this.priority = obj.priority;
		this.dueBy = obj.dueBy && moment(obj.dueBy).locale('en').format(this.dateFormat);
		this.workspaceId = obj.workspaceId;
		this.hasDeletedStatus = obj.hasDeletedStatus
	}

	static getFilterOptions(entityType) {
		switch (entityType) {
			case ENTITY_TYPE.PROJECT_TASK:
				return this.getProjecTasksFilterOptions();
			case ENTITY_TYPE.TICKET:
				return this.getTicketFilterOptions();
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
			case ENTITY_TYPE.IT_TASK:
				return this.getPCRFilterOptions();

		}
	}

	static getTicketFilterOptions() {
		return [
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'responder_id',
				value: null,
				valuePath: 'userId'
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'status',
				value: this.getTicketStatusFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'priority',
				value: this.getPriorityFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'group_id',
				value: this.getGroupFilter
			},
			{
				operator: FILTER_OPERATORS.IS,
				condition: 'planned',
				value: this.getTPCRPlanTypeFilter
			},
			{
				operator: FILTER_OPERATORS.IS_GREATER_THAN,
				condition: 'planned_end_date',
				value: this.getTPCRStatusTypeFilter
			}
		]
	}
	static getPCRFilterOptions() {
		return [
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'owner_id',
				value: null,
				valuePath: 'userId'
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'status',
				value: this.getPCRStatusFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'priority',
				value: this.getPriorityFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'group_id',
				value: this.getGroupFilter
			},
			{
				operator: FILTER_OPERATORS.IS,
				condition: 'planned',
				value: this.getTPCRPlanTypeFilter
			},
			{
				operator: FILTER_OPERATORS.IS_GREATER_THAN,
				condition: 'planned_end_date',
				value: this.getTPCRStatusTypeFilter
			}
		];
	}

	static getProjecTasksFilterOptions() {
		return [
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: this.getProjectUserCondition,
				value: null,
				valuePath: 'userId'
			},
			{
				operator: FILTER_OPERATORS.IS,
				condition: 'issue_type.level',
				value: 'standard'
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'status_id',
				value: this.getPCRStatusFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'priority_id',
				value: this.getPriorityFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN,
				condition: 'project_id',
				value: this.getProjectFilter
			},
			{
				operator: FILTER_OPERATORS.IS_IN_THE_RANGE,
				condition: 'due_by',
				value: this.getProjectTaskDueByFilter
			}
		];
	}

	static getOwnerMapping() {
		return {
			PCR: 'owner_id',
			ticket: 'responder_id',
			project_task: 'owner_id'
		}
	}

	@action
	static getPCRStatusFilter({ statusId }){
		return statusId === MANAGE_ASSIGNMENT.STATUS.ALL ? UNRESOLVED_STATUS_ID.PCR : statusId;
	}

	@action
	static getPriorityFilter({ priorityId }){
		return priorityId === MANAGE_ASSIGNMENT.STATUS.ALL ? null : priorityId;
	}

	@action
	static getGroupFilter({ groupId }){
		return groupId === MANAGE_ASSIGNMENT.STATUS.ALL ? null : groupId;
	}

	@action
	static getProjectFilter({ projectId }){
		return projectId === MANAGE_ASSIGNMENT.STATUS.ALL ? null : projectId;
	}

	@action
	static getTicketStatusFilter({ statusId }){
		return statusId === MANAGE_ASSIGNMENT.STATUS.ALL ? UNRESOLVED_STATUS_ID.TICKET : statusId;
	}

	@action
	static getProjectUserCondition({ assignmentType }){
		return assignmentType === MANAGE_ASSIGNMENT.TYPE.UNASSIGNED ? 'owner_id' : 'owner.fs_user_id';
	}

	@action
	static getProjectTaskDueByFilter({ statusType }) {
		switch (statusType) {
			case MANAGE_ASSIGNMENT.STATUS.OVERDUE:
				return END_DATE_STATUS.OVERDUE.PROJECT_TASK;
			case MANAGE_ASSIGNMENT.STATUS.DUE_TODAY:
				return END_DATE_STATUS.DUE_TODAY.PROJECT_TASK;
			default:
				return null;
		}
	}

	@action
	static getTPCRStatusTypeFilter({ statusType }) {
		switch (statusType) {
			case MANAGE_ASSIGNMENT.STATUS.OVERDUE:
				return END_DATE_STATUS.OVERDUE.TPCR;
			case MANAGE_ASSIGNMENT.STATUS.DUE_TODAY:
				return END_DATE_STATUS.DUE_TODAY.TPCR;
			default:
				return null;
		}
	}

	@action
	static getProjectTaskPlanTypeFilter({ planType }) {
		if (planType !== MANAGE_ASSIGNMENT.STATUS.ALL) {
			return (+(planType === MANAGE_ASSIGNMENT.STATUS.PLANNED)).toString();
		}
		return null;
	}

	@action
	static getTPCRPlanTypeFilter({ planType }) {
		if (planType !== MANAGE_ASSIGNMENT.STATUS.ALL) {
			return (planType === MANAGE_ASSIGNMENT.STATUS.PLANNED).toString();
		}
		return null;
	}

	static deserilizedMappingKeys(entityType) {
		switch (entityType) {
			case ENTITY_TYPE.TICKET:
				return this.deserilizedTicketMappingKeys();
			case ENTITY_TYPE.PROJECT_TASK:
				return this.deserilizedProjectTaskMappingKeys();
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
				return this.deserilizedPCRMappingKeys();
			case ENTITY_TYPE.IT_TASK:
				return null;

		}
	}

	static workItemDeserilizedMappingKeys(entityType) {
		switch (entityType) {
			case ENTITY_TYPE.TICKET:
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
				return this.deserilizedTicketMappingKeys();
			case ENTITY_TYPE.IT_TASK:
			case ENTITY_TYPE.PROJECT_TASK:
				return this.deserilizedProjectTaskMappingKeys();
		}
	}

	static deserilizedTicketMappingKeys() {
		return {
			title: 'subject'
		}
	}

	static deserilizedPCRMappingKeys() {
		return {
			title: 'ticketSubject'
		}
	}

	static deserilizedProjectTaskMappingKeys() {
		return {
			humanDisplayId: 'key',
			plannedStartDate: 'start_date',
			plannedEndDate: 'due_by',
			plannedEffort: 'effort'
		}
	}

}
