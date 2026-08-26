import Model, { attr } from '@ember-data/model';

export default class ApplicationSyncStatusModel extends Model {
	@attr overallStatus;
	@attr applicationId;
	@attr appUserSyncStatus;
	@attr appUserUsageSyncStatus;
	@attr totalUserCount;
	@attr successUserCount;
	@attr overallStatus;
	@attr hasSyncStatus;
	@attr configId;
	@attr integrationId;
}
