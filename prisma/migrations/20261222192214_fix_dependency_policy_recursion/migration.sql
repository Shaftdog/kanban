SET LOCAL lock_timeout='5s';
CREATE SCHEMA kanban_private;
REVOKE ALL ON SCHEMA kanban_private FROM PUBLIC,anon,authenticated;
GRANT USAGE ON SCHEMA kanban_private TO authenticated;
-- Boolean-only ownership helpers avoid self-referential policy recursion.
CREATE FUNCTION kanban_private.owns_milestone(target_id text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId"
 WHERE m.id=target_id AND p."userId"=(SELECT auth.uid())::text)
$$;
CREATE FUNCTION kanban_private.owns_task(target_id text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS (SELECT 1 FROM public.tasks t JOIN public.milestones m ON m.id=t."milestoneId" JOIN public.projects p ON p.id=m."projectId"
 WHERE t.id=target_id AND p."userId"=(SELECT auth.uid())::text)
$$;
REVOKE ALL ON FUNCTION kanban_private.owns_milestone(text),kanban_private.owns_task(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION kanban_private.owns_milestone(text),kanban_private.owns_task(text) TO authenticated;
ALTER POLICY "milestones_insert_own" ON public.milestones WITH CHECK ((EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id=milestones."statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnMilestoneId" IS NULL OR kanban_private.owns_milestone("dependsOnMilestoneId")));
ALTER POLICY "tasks_insert_own" ON public.tasks WITH CHECK ((EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id=tasks."statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnTaskId" IS NULL OR kanban_private.owns_task("dependsOnTaskId")));
ALTER POLICY "milestones_update_own" ON public.milestones WITH CHECK ((EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id=milestones."statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnMilestoneId" IS NULL OR kanban_private.owns_milestone("dependsOnMilestoneId")));
ALTER POLICY "tasks_update_own" ON public.tasks WITH CHECK ((EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id=tasks."statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnTaskId" IS NULL OR kanban_private.owns_task("dependsOnTaskId")));
