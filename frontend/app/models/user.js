import DS from 'ember-data';
const { Model, attr, belongsTo } = DS;
import { inject as service } from '@ember/service';
import { alias } from '@ember/object/computed';

export default class User extends Model {
	@service intl;
	@service currentUser;

	@attr('string') avatarUrl;

	// Below attributes are cross checked with API documentation
	@attr('boolean') active;
	@attr('boolean', { defaultValue: false }) deleted;   // deactivated/deleted
	@attr('boolean', { defaultValue: false }) forgotten;

	@attr('string') firstName;
	@attr('string') lastName;
	@attr('string') name; // fname + lname backend concatenated
	@attr('string') email;
	@attr('string') address;
	@attr('string') backgroundInformation;
	@attr('string') jobTitle;
	@attr('string') language;
	@attr('string') timeFormat;
	@attr('string') timeZone;
	@attr('string') primaryEmail;

	@attr('string') mobile;
	@alias('mobile') mobilePhoneNumber;

	@attr('string') phone;
	@alias('phone') workPhoneNumber;

	@attr('number') reportingManagerId;

	@attr('boolean') hasLoggedIn;
	@attr('boolean') canSeeAllTicketsFromAssociatedDepartments;

	@attr() externalId;
	@attr() customFields;

	@attr() departmentId;
	@belongsTo('department') department;

	@attr('number') locationId;
	@belongsTo('location', { async: false }) location;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

	@attr('number') userRole;

	get fullName() {
		return this.name || `${this.firstName || ''} ${this.lastName || ''}`;
	}

	get displayName() {
		let displayName = this.fullName;

		if(parseInt(this.id) === this.currentUser.userId) {
			displayName += ` (${this.intl.t('fs.common.me')})`;
		}

		if (this.deleted) {
			if (this.forgotten) {
				// Forgotten user case (do nothing here, as the name is already updated to `Forgotten user` at BE level)
			} else {
				displayName += ` (${this.intl.t('fs.common.deactivated')})`;
			}
		}

		// As part of journeys we have introduced a new user role called `Guest User`
		// This is a temporary role for users who are not yet part of the organization
		if (this.isGuestUser) {
			displayName += ` (${this.intl.t('fs.common.guest_user')})`;
		}

		return displayName;
	}

	get isGuestUser() {
		return this.userRole === 2;
	}

	get profileAvatarUrl() {
		if (this.deleted) {
			// Default to grey image for both deactivated and forgotten user cases
			return '/a/assets/images/profile_blank.gif';
		}
		return this.avatarUrl;
	}

	get fullNameWithPhone() {
		if(this.forgotten || this.deleted) return this.phone || this.mobile;

		// to avoid getting (me) in the name, we are ignoring this.displayName
		return `${this.fullName} <${this.phone || this.mobile}>`;
	}

	get fullNameWithEmail() {
		if(this.forgotten || this.deleted) return this.email;
		
		// to avoid getting (me) in the name, we are ignoring this.displayName
		return `${this.fullName} <${this.email}>`;
	}
}
