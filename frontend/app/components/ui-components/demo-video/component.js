import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

export default class DemoVideoComponent extends Component {
	@tracked didVideoLoad = false;
  @tracked showVideoDialog = false;
}