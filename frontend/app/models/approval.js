import DS from 'ember-data';
import { A } from '@ember/array';

const { Model, attr, belongsTo } = DS;

export default Model.extend({
	memberId: attr('number'),
	memberName: attr('string'),
	userId: attr('number'),
	latestRemark: attr('string'),
	delegatee: attr({}),
	delegateeId: attr('number'),
	delegateeName: attr('string'),
	approvalStatus: attr('raw', {
		defaultValue() {
			return {};
		}
	}),
	type: attr({}),
	status: attr({}),
	remark: attr('raw', {
		defaultValue() {
			return A([]);
		}
	}),
	levelId: attr('number'),
	approvalLevelStatus: attr('number'),
	responseDetails: attr({}),
	lastRemindedAt: attr('date'),

	//PurchaseOrder Approvals
	createdAt: attr('string'),
	updatedAt: attr('string'),
	triggeredAt: attr('string'),
	memberToken: attr('string'),
	delegateeToken: attr('string'),
	member: belongsTo('user', {async:true}),
	user: belongsTo('user'),
	approvalType:attr('number'),
	approvers: attr('raw', {
		defaultValue() {
			return A([]);
		}
	}),

	// Ticket Approvals
	ticketId: attr('number', { readOnly: true }),
	// PIR Approvals
	postIncidentReportId: attr('number', { readOnly: true }),
	// Change Approvals
	changeId: attr('number', { readOnly: true }),
	emailContent: attr('string', { defaultValue: "" })
});
