import { module, test } from "qunit";
import { setupTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";

module("Unit | Service | profile-avatar", function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	let _avatarService;

	hooks.beforeEach(function () {
		const AvatarService = this.owner.factoryFor("service:profile-avatar");
		_avatarService = AvatarService.create();
	});

	// 1.
	test("profile avatar service exists", function (assert) {
		assert.ok(_avatarService);
	});

	// 2.
	test("getAvatarUrl with no actorId should throw error", async function (assert) {
		const promise = _avatarService.getAvatarUrl(null);

		await assert.rejects(
			promise,
			"Promise rejected with message 'actorId' is required to generate avatar url' as expected"
		);
	});

	// 3.
	test("check for empty avatar url response when calling getAvatarUrl with valid actorId", async function (assert) {
		const done = assert.async(1);
		const MOCK_ACTOR_ID = "1";

		this.server.get(
			"/api/_/users/:id/profile_image_no_blank",
			{ image_url: "" },
			200
		);

		_avatarService.getAvatarUrl(MOCK_ACTOR_ID).then(({ image_url }) => {
			assert.equal(
				image_url,
				"",
				"Received empty image_url response as expected"
			);
			done();
		});
	});

	// 4.
	test("check for valid avatar url response when calling getAvatarUrl with valid actorId", async function (assert) {
		const done = assert.async(1);
		const md5 = this.owner.lookup("service:md5");
		const MOCK_ACTOR_ID = "1";
		const MOCK_AVATAR_URL = "https://picsum.photos/200";

		this.server.get(
			"/api/_/users/:id/profile_image_no_blank",
			function (schema, request) {
				assert.equal(
					request.queryParams.hashval,
					md5.encrypt("actor_id:" + MOCK_ACTOR_ID),
					"queryParams md5 hashval encryption is valid as expected"
				);
				return { image_url: MOCK_AVATAR_URL };
			},
			200
		);

		_avatarService.getAvatarUrl(MOCK_ACTOR_ID).then(({ image_url }) => {
			assert.equal(
				image_url,
				MOCK_AVATAR_URL,
				"Received valid image_url response as expected"
			);
			done();
		});
	});
});
