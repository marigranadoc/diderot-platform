import {applicationLabels,type ApplicationStatus} from '../lib/campaign-applications';
import {campaignKinds} from '../lib/live-campaigns';

const date=new Intl.DateTimeFormat('pt-BR',{dateStyle:'short',timeZone:'America/Sao_Paulo'});

export default function CampaignApplicationStatus({application}:{application:ApplicationStatus}){
  return <>
    <p><strong>{applicationLabels[application.state]}</strong> · {campaignKinds[application.modality]}</p>
    <p>Enviada em <time dateTime={application.created_at}>{date.format(new Date(application.created_at))}</time>
      {application.decided_at&&<> · Decisão em <time dateTime={application.decided_at}>{date.format(new Date(application.decided_at))}</time></>}
    </p>
    {application.decision_reason&&<p style={{whiteSpace:'pre-wrap'}}>{application.decision_reason}</p>}
  </>;
}
