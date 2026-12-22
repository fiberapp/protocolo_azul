// Comprueba el esquema en un PostgreSQL local (PGlite), sin tocar ningún servidor. Uso: npm test
import {PGlite} from '@electric-sql/pglite'; import {readFileSync} from 'node:fs'; import assert from 'node:assert/strict';
const db=new PGlite(); const sql=readFileSync(new URL('../supabase/esquema.sql',import.meta.url),'utf8');
await db.exec(`create role anon; create role authenticated; create schema auth; create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('app.uid',true),'')::uuid $$; grant usage on schema auth,public to anon,authenticated;`);
await db.exec(sql); await db.exec(sql); // repetible
const C='11111111-1111-1111-1111-111111111111',G='22222222-2222-2222-2222-222222222222',X='33333333-3333-3333-3333-333333333333';
await db.exec(`insert into coordinadores values('${C}','c'); insert into guardianes(user_id,nombre,estado) values('${G}','g','aprobado')`);
const as=async(rol,uid,q)=>{ await db.exec(`reset role; select set_config('app.uid','${uid||''}',false); set role ${rol}`); try{ return (await db.query(q)).rows; } finally{ await db.exec('reset role'); } };
const no=async(n,rol,uid,q)=>{ await assert.rejects(()=>as(rol,uid,q),n); console.log('ok  ',n); };
const si=(n,c)=>{ assert.ok(c,n); console.log('ok  ',n); };
const U='a'.repeat(16),T='b'.repeat(48);
await as('anon','',`select activar_alerta('${U}','${T}','Ana Prueba','ficha secreta',-16.51234,-68.12345)`);
await no('el público no lee la tabla de alertas','anon','','select * from alertas');
await no('el público no puede cerrar alertas ajenas','anon','','update alertas set activa=false');
await no('nadie lee la huella del testigo','authenticated',C,'select token_hash from alertas');
await no('el público no lee guardianes','anon','','select * from guardianes');
await no('el público no lee pedidos','anon','','select * from pedidos');
await no('nadie se aprueba solo como guardián','anon','',`insert into guardianes(nombre,estado) values('x','aprobado')`);
await no('nadie se hace coordinador','authenticated',X,`insert into coordinadores values('${X}','x')`);
let r=await as('anon','','select * from alertas_cerca(-16.51,-68.12)');
si('el público ve la alerta sin nombre, ficha ni punto exacto',r.length===1&&r[0].persona!=='Ana Prueba'&&r[0].ficha===null&&r[0].lat===-16.51);
si('una cuenta cualquiera ve lo mismo que el público',(await as('authenticated',X,'select * from alertas_cerca(-16.51,-68.12)'))[0].ficha===null);
si('una cuenta cualquiera no lee el panel',(await as('authenticated',X,'select uid from alertas')).length===0);
si('el guardián aprobado ve la ficha',(await as('authenticated',G,'select * from alertas_cerca(-16.51,-68.12)'))[0].ficha==='ficha secreta');
si('fuera de 5 km no aparece',(await as('anon','','select * from alertas_cerca(-16.60,-68.12)')).length===0);
si('la coordinación lee alertas',(await as('authenticated',C,'select uid from alertas')).length===1);
si('un testigo falso no cierra',(await as('anon','',`select cerrar_alerta('${U}','${'c'.repeat(48)}') v`))[0].v===false);
si('la familia cierra con su testigo',(await as('anon','',`select cerrar_alerta('${U}','${T}') v`))[0].v===true);
si('cerrada, deja de verse',(await as('anon','','select * from alertas_cerca(-16.51,-68.12)')).length===0);
await as('anon','',`insert into pedidos(uid,nombre,estado) values('CA-1','n','enviado')`);
si('se consulta el estado de un pedido',(await as('anon','',`select * from estado_pedidos('{CA-1}')`))[0].estado==='enviado');
si('contador de visitas',Number((await as('anon','',`select registrar_visita('${X}') v`))[0].v)===1);
for (const [n,q] of [['solicitud de guardián',`insert into guardianes(nombre,tipo,zona,estado,documentos) values('n','Vecino','z','pendiente','ci')`],['salida',`insert into salidas(persona,motivo,acompanante,desde,hasta) values('p','m','a',now(),now())`],['evento',`insert into eventos(alerta,tipo,detalle) values('x','replica','d')`]]) { await as('anon','',q); si('el público puede enviar: '+n,true); }
await no('el evento con tipo inventado se rechaza','anon','',`insert into eventos(tipo) values('<img>')`);
await as('authenticated',C,`update guardianes set estado='aprobado' where nombre='n'`);
si('la coordinación aprueba guardianes',(await as('authenticated',C,`select estado from guardianes where nombre='n'`))[0].estado==='aprobado');
console.log('Todo correcto');
