import Component from '@ember/component';

/*

	Extra options:

	link:{
		text:"text to be displayed. ex: undo",
			route:"ember model route",
			href:"direct/href/",
			action:function(){
			// Your logic
		}
	}

	type of link priority route >> href >> action


*/
export default Component.extend({
	classNames:'toaster__container',
	attributeBindings: ['aria-live'],
	'aria-live': 'polite'
});
