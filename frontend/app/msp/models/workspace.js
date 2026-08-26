import Workspace from 'freshservice/models/workspace';
import { equal } from 'macro-decorators';
import { DEFAULT_CLIENT_ID, MSP_CLIENT_ID } from 'freshservice/constants/clients/common';

export default class MSPWorkspace extends Workspace {
    @equal('id', `${DEFAULT_CLIENT_ID}`) isDefaultClient;
    @equal('id', `${MSP_CLIENT_ID}`) isMSPClient;
}