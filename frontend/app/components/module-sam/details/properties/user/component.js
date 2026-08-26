import Component from '@glimmer/component';

export default class User extends Component {

  get userName() {
		return this.args.model.managedBy.name;
  }
  
  get imageSrc() {
		return this.args.model.managedBy.avatar_url;
  }
  
  get managedByUrl() {
		return `/users/${this.args.model.managedById}`;
  }

  get managedByEmail() {
		return this.args.model.managedBy.email;
	}

}
