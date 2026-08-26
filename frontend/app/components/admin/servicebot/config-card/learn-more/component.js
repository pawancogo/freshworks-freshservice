import Component from '@glimmer/component';
import { ONCALL_URL } from 'freshservice/constants/admin/servicebot/common';

export default class ServiceBotLearMoreComponent extends Component{
    onCallUrl = ONCALL_URL
}