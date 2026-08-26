import Component from '@ember/component';

export default Component.extend({

	actions: {
    onselect(opt){
			this.select.actions.choose(opt);
		},
		mouseEnter(opt){
			this.select.actions.highlight(opt);
		}
	}
});
