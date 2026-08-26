import { A } from '@ember/array';
import DS from 'ember-data';
import { buildValidations, validator } from 'ember-cp-validations';

const { Model, attr } = DS;

const AlertTicketValidations = buildValidations({
	subject: validator('presence', { presence: true, ignoreBlank: true, }),
	description: [
		validator('presence', true),
		validator('rich-text-validator', {
			messageKey: 'fs.validation.required'
		})
	],
	status: validator('presence', true),
	workspaceId: validator('presence', true)
});

/**
 Alert Ticket Model

 @description This model is used when associating one or more alert with a new incident
 @module Models
 @public
 */
export default class AlertTicketModel extends  Model.extend(AlertTicketValidations) {

	/**
	 * @description: Display id of the ticket associated with the given alert
	 */
	@attr('number') displayId;

	/**
	 * @description: Subject of the ticket
	 */
	@attr('string') subject;

	/**
	 * @description: Detailed description of the ticket
	 */
	@attr('string') description;

	/**
	 * @description: Status of the ticket
	 */
	@attr('number') status;

	/**
	 * @description: Priority of the ticket
	 * @possible_values: (1 - Low, 2 - Medium, 3 - High, 4 - Urgent)
	 */
	@attr('number') priority;

	/**
	 * @description: List of tags associated with the ticket
	 */
	@attr('raw', {
		defaultValue() {
			return A([]);
		},
		for: 'multiSelect'
	}) tags;

	/**
	 * @description: Requester id of the association creator
	 */
	@attr('number') requesterId;

	/**
	 * @description: List of alert ids associated with the ticket
	 */
	@attr('raw', {
		defaultValue() {
			return A([]);
		}
	}) alertIds;

	/**
	* @createdAt: Created date of the ticket
	*/
	@attr('date') createdAt;

	/**
	* @dueBy: Due date of the ticket
	*/
	@attr('date') dueBy;

	/**
	 * @description: Group id to which the ticket is being assigned to
	 */
	@attr('number', { defaultValue: null }) groupId;

	/**
	 * @description: Workspace Id of the alert
	 */
	@attr('number') workspaceId;

	/**
	 * @description: ticket_type of the incident - incident - 5 | major incident - 10
	 */
	@attr('number') ticketType;
}
