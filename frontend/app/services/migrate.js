import Service, { inject as service } from '@ember/service';

export default class MigrateService extends Service {
	@service boardMigrate;

	migrates = [this.boardMigrate]

	async migrate() {
		await Promise.all(this.migrates.map(migrate => migrate.migrate()));
	}
}
