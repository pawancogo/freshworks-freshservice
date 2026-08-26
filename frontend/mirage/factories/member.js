import { Factory } from 'ember-cli-mirage';

export default Factory.extend({
	colorCode() {
		return '#fff';
	},
	afterCreate(member, server) {
		if(!member.user) {
			member.update({ user:  server.create('user')});
		}		
	}
});