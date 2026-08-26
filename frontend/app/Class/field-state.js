import { tracked } from '@glimmer/tracking';

// Useful for cases where we need to track the state of a field
// Ex: BR, Marketplace, etc.,
export default class FieldState {
	@tracked editable = true;
	@tracked required = false;
	@tracked hidden = false;
	@tracked inValid = false;
	@tracked choices = [];
}