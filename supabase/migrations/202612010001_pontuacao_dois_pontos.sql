                begin;
                -- Versao 5: dois pontos por leitura concluida e por resposta correta.
                alter table public.jornadas drop constraint jornadas_regra_pontos_check, add constraint jornadas_regra_pontos_check check(regra_pontos in(2,3,4,5));
                alter table public.evento_alunos drop constraint evento_alunos_regra_pontos_check, add constraint evento_alunos_regra_pontos_check check(regra_pontos in(2,3,4,5));
                alter table clube_private.avaliacoes_niveis drop constraint avaliacoes_niveis_regra_pontos_check, add constraint avaliacoes_niveis_regra_pontos_check check(regra_pontos in(2,3,4,5));
                alter table public.jornadas alter column regra_pontos set default 5;
                alter table public.evento_alunos alter column regra_pontos set default 5;
                update public.jornadas j set regra_pontos=5 where not exists(select 1 from public.tentativas t where t.jornada_id=j.id) and not exists(select 1 from clube_private.conquistas_niveis c where c.contexto_id=j.id and c.evento=false) and not exists(select 1 from clube_private.conclusoes_jornadas c where c.contexto_id=j.id and c.evento=false);
                update public.evento_alunos j set regra_pontos=5 where not exists(select 1 from public.tentativas t where t.evento_participante_id=j.id) and not exists(select 1 from clube_private.conquistas_niveis c where c.contexto_id=j.id and c.evento=true) and not exists(select 1 from clube_private.conclusoes_jornadas c where c.contexto_id=j.id and c.evento=true);
                do $constraints$ declare definition text;begin
                select pg_get_constraintdef(oid) into definition from pg_constraint where conrelid='public.tentativas'::regclass and conname='avaliacao_historia_consistente';
                definition:=replace(definition,'''4''::text])','''4''::text, ''5''::text])');
                definition:=replace(definition,'ELSE 20','ELSE CASE WHEN avaliacao_historia->>''version''=''5'' THEN 2+2*(avaliacao_historia->>''questions'')::integer ELSE 20 END');
                alter table public.tentativas drop constraint avaliacao_historia_consistente;
                execute 'alter table public.tentativas add constraint avaliacao_historia_consistente '||definition;
                select pg_get_constraintdef(oid) into definition from pg_constraint where conrelid='clube_private.avaliacoes_niveis'::regclass and conname='avaliacao_regra_valores';
                alter table clube_private.avaliacoes_niveis drop constraint avaliacao_regra_valores;
                execute 'alter table clube_private.avaliacoes_niveis add constraint avaliacao_regra_valores check ('||substring(definition from 8 for length(definition)-8)||' or (regra_pontos=5 and unidades_leitura=2*historias and unidades_questoes=2*acertos and unidades=2*historias+2*acertos))';
                end $constraints$;
                do $functions$ declare target record;definition text;begin
                for target in select p.oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in('clube_private','public') and p.prokind='f' loop
                definition:=pg_get_functiondef(target.oid);
                if position('=4' in definition)>0 or position('rule' in definition)>0 or position('scoreVersion' in definition)>0 then
                definition:=replace(definition,'case when rule=4 then 10+5*total','case when rule=5 then 2+2*total when rule=4 then 10+5*total');
                definition:=replace(definition,'case when rule=4 then 5*(corrected-hits)','case when rule=5 then 2*(corrected-hits) when rule=4 then 5*(corrected-hits)');
                definition:=replace(definition,'case when rule=4 then 5*hits','case when rule=5 then 2*hits when rule=4 then 5*hits');
                definition:=replace(definition,'case when rule=4 then 5::numeric','case when rule=5 then 2::numeric when rule=4 then 5::numeric');
                definition:=replace(definition,'case when rule=4 then 5','case when rule=5 then 2 when rule=4 then 5');
                definition:=replace(definition,'case when rule=4 then 1','case when rule=5 then 1 when rule=4 then 1');
                definition:=replace(definition,'case when v.regra_pontos=4 then 10*v.historias+5*v.questoes','case when v.regra_pontos=5 then 2*v.historias+2*v.questoes when v.regra_pontos=4 then 10*v.historias+5*v.questoes');
                definition:=replace(definition,'case when v.regra_pontos=4 then 5*v.questoes-v.unidades_questoes','case when v.regra_pontos=5 then 2*v.questoes-v.unidades_questoes when v.regra_pontos=4 then 5*v.questoes-v.unidades_questoes');
                definition:=replace(definition,'case when clube_private.regra_contexto(a.aluno_id,coalesce(a.evento_participante_id,a.jornada_id),a.evento_participante_id is not null)=4 then 5','case when clube_private.regra_contexto(a.aluno_id,coalesce(a.evento_participante_id,a.jornada_id),a.evento_participante_id is not null)=5 then 2 when clube_private.regra_contexto(a.aluno_id,coalesce(a.evento_participante_id,a.jornada_id),a.evento_participante_id is not null)=4 then 5');
                definition:=replace(definition,'case when clube_private.regra_contexto(student,context_id,is_event)=4 then 10*stories+5*questions','case when clube_private.regra_contexto(student,context_id,is_event)=5 then 2*stories+2*questions when clube_private.regra_contexto(student,context_id,is_event)=4 then 10*stories+5*questions');
                definition:=replace(definition,'case when clube_private.regra_contexto(t.aluno_id,coalesce(t.evento_participante_id,t.jornada_id),t.evento_participante_id is not null)=4 then 5::numeric','case when clube_private.regra_contexto(t.aluno_id,coalesce(t.evento_participante_id,t.jornada_id),t.evento_participante_id is not null)=5 then 2::numeric when clube_private.regra_contexto(t.aluno_id,coalesce(t.evento_participante_id,t.jornada_id),t.evento_participante_id is not null)=4 then 5::numeric');
                definition:=replace(definition,'then 10 else 0 end reading','then case when rule=5 then 2 else 10 end else 0 end reading');
                definition:=replace(definition,')=4 then (clube_private.avaliacao_calcular',')>=4 then (clube_private.avaliacao_calcular');
                definition:=replace(definition,'is not null)=4)','is not null)>=4)');
                definition:=replace(definition,'in(''3'',''4'')','in(''3'',''4'',''5'')');
                execute definition;
                end if;
                end loop;
                end $functions$;
                notify pgrst,'reload schema';
                commit;
