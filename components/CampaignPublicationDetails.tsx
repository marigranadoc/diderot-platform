import {fields,type Field,type Section} from '../lib/campaign-briefing';
import {campaignDate,campaignKinds,type CampaignSnapshot} from '../lib/live-campaigns';

const sections:Record<Section,string> = {
  requirements:'Requisitos',deliverables:'Entregáveis',rights:'Direitos de uso',compensation:'Remuneração',
};
const fieldLabels:Record<string,string> = {
  organic:'Uso orgânico',paid:'Uso em mídia paga',image_voice:'Uso de imagem e voz',
};
const currency=new Intl.NumberFormat('pt-BR',{style:'currency',currency:'BRL'});
const percent=new Intl.NumberFormat('pt-BR',{style:'percent',maximumFractionDigits:2});

function fieldValue(field:Field,value:string|number|boolean|null|undefined){
  if(value===undefined||value===null||value==='')return null;
  if(typeof value==='boolean')return value?'Sim':'Não';
  if(typeof value==='number'&&field.type==='money')return currency.format(value/100);
  if(typeof value==='number'&&field.type==='percent')return percent.format(value/10000);
  if(field.type==='date')return campaignDate(String(value));
  return String(value);
}

export default function CampaignPublicationDetails({campaign}:{campaign:CampaignSnapshot}){
  return <>
    <p>{campaign.brand} · {campaignKinds[campaign.campaign_type]}{campaign.category&&' · '+campaign.category}</p>
    <p>{campaign.description}</p>
    {campaign.objective&&<p><strong>Objetivo</strong> {campaign.objective}</p>}
    <dl className="campaign-dates">
      <div><dt>Prazo para candidatura</dt><dd>{campaignDate(campaign.application_deadline)}</dd></div>
      <div><dt>Início</dt><dd>{campaignDate(campaign.starts_on)}</dd></div>
      <div><dt>Encerramento</dt><dd>{campaignDate(campaign.ends_on)}</dd></div>
    </dl>
    {campaign.slots.length>0&&<h2>Vagas e condições</h2>}
    <div className="campaign-list">
      {campaign.slots.map(slot=><article className="service-card" key={slot.modality}>
        <h3>{campaignKinds[slot.modality]} · {slot.quantity} {slot.quantity===1?'vaga':'vagas'}</h3>
        {(Object.keys(sections) as Section[]).map(section=>{
          const entries=fields[section].flatMap(field=>{
            const value=fieldValue(field,slot[section][field.key]);
            return value===null?[]:[{label:fieldLabels[field.key]??field.label,value}];
          });
          return entries.length>0&&<section aria-label={sections[section]} key={section}>
            <h4>{sections[section]}</h4>
            <dl>{entries.map(({label,value})=><div key={label}><dt><strong>{label}</strong></dt><dd style={{whiteSpace:'pre-wrap'}}>{value}</dd></div>)}</dl>
          </section>;
        })}
      </article>)}
    </div>
  </>;
}
