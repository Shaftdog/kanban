-- kanban-staging: preserve Prisma owner access and authenticated per-user Data API access.
-- Verified against Shaftdog/kanban @ 8dfc134634d9ee708e83e926ed17dd84b64aa4d7.
-- No data deletion, credentials, auth-account changes, or FORCE RLS.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
DO $$ BEGIN
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r') <> 9
 OR EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public') THEN
  RAISE EXCEPTION 'Unexpected public schema/policies: inspect before applying';
 END IF;
END $$;
ALTER TABLE public."users" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."users" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."columns" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."columns" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."tags" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."tags" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."projects" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."projects" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."milestones" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."milestones" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."tasks" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."tasks" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."task_tags" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."task_tags" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."ai_recommendations" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."ai_recommendations" FROM PUBLIC, anon, authenticated;
ALTER TABLE public."_prisma_migrations" ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public."_prisma_migrations" FROM PUBLIC, anon, authenticated;
-- Migration history is administrative, not a browser/server API resource.
REVOKE ALL PRIVILEGES ON TABLE public._prisma_migrations FROM service_role;
-- Prevent the Prisma/postgres table creator from restoring broad defaults on future tables.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE public."users" TO authenticated;
CREATE POLICY "users_select_own" ON public."users" FOR SELECT TO authenticated USING (id=(SELECT auth.uid())::text);
CREATE POLICY "users_insert_own" ON public."users" FOR INSERT TO authenticated WITH CHECK (id=(SELECT auth.uid())::text);
CREATE POLICY "users_update_own" ON public."users" FOR UPDATE TO authenticated USING (id=(SELECT auth.uid())::text) WITH CHECK (id=(SELECT auth.uid())::text);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."columns" TO authenticated;
CREATE POLICY "columns_select_own" ON public."columns" FOR SELECT TO authenticated USING ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "columns_insert_own" ON public."columns" FOR INSERT TO authenticated WITH CHECK ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "columns_update_own" ON public."columns" FOR UPDATE TO authenticated USING ("userId" = (SELECT auth.uid())::text) WITH CHECK ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "columns_delete_own" ON public."columns" FOR DELETE TO authenticated USING ("userId" = (SELECT auth.uid())::text);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."tags" TO authenticated;
CREATE POLICY "tags_select_own" ON public."tags" FOR SELECT TO authenticated USING ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "tags_insert_own" ON public."tags" FOR INSERT TO authenticated WITH CHECK ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "tags_update_own" ON public."tags" FOR UPDATE TO authenticated USING ("userId" = (SELECT auth.uid())::text) WITH CHECK ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "tags_delete_own" ON public."tags" FOR DELETE TO authenticated USING ("userId" = (SELECT auth.uid())::text);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."projects" TO authenticated;
CREATE POLICY "projects_select_own" ON public."projects" FOR SELECT TO authenticated USING ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "projects_insert_own" ON public."projects" FOR INSERT TO authenticated WITH CHECK (("userId" = (SELECT auth.uid())::text) AND ("statusColumnId" IS NULL OR EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "projects_update_own" ON public."projects" FOR UPDATE TO authenticated USING ("userId" = (SELECT auth.uid())::text) WITH CHECK (("userId" = (SELECT auth.uid())::text) AND ("statusColumnId" IS NULL OR EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "projects_delete_own" ON public."projects" FOR DELETE TO authenticated USING ("userId" = (SELECT auth.uid())::text);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."milestones" TO authenticated;
CREATE POLICY "milestones_select_own" ON public."milestones" FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text));
CREATE POLICY "milestones_insert_own" ON public."milestones" FOR INSERT TO authenticated WITH CHECK ((EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnMilestoneId" IS NULL OR EXISTS (SELECT 1 FROM public.milestones d JOIN public.projects p ON p.id=d."projectId" WHERE d.id=milestones."dependsOnMilestoneId" AND p."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "milestones_update_own" ON public."milestones" FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text)) WITH CHECK ((EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnMilestoneId" IS NULL OR EXISTS (SELECT 1 FROM public.milestones d JOIN public.projects p ON p.id=d."projectId" WHERE d.id="dependsOnMilestoneId" AND p."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "milestones_delete_own" ON public."milestones" FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = "projectId" AND p."userId" = (SELECT auth.uid())::text));

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."tasks" TO authenticated;
CREATE POLICY "tasks_select_own" ON public."tasks" FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text));
CREATE POLICY "tasks_insert_own" ON public."tasks" FOR INSERT TO authenticated WITH CHECK ((EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnTaskId" IS NULL OR EXISTS (SELECT 1 FROM public.tasks d JOIN public.milestones m ON m.id=d."milestoneId" JOIN public.projects p ON p.id=m."projectId" WHERE d.id=tasks."dependsOnTaskId" AND p."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "tasks_update_own" ON public."tasks" FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text)) WITH CHECK ((EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text)) AND EXISTS (SELECT 1 FROM public.columns c WHERE c.id="statusColumnId" AND c."userId"=(SELECT auth.uid())::text) AND ("dependsOnTaskId" IS NULL OR EXISTS (SELECT 1 FROM public.tasks d JOIN public.milestones m ON m.id=d."milestoneId" JOIN public.projects p ON p.id=m."projectId" WHERE d.id="dependsOnTaskId" AND p."userId"=(SELECT auth.uid())::text)));
CREATE POLICY "tasks_delete_own" ON public."tasks" FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.milestones m JOIN public.projects p ON p.id=m."projectId" WHERE m.id="milestoneId" AND p."userId"=(SELECT auth.uid())::text));

GRANT SELECT, INSERT, DELETE ON TABLE public."task_tags" TO authenticated;
CREATE POLICY "task_tags_select_own" ON public."task_tags" FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.tasks t JOIN public.milestones m ON m.id=t."milestoneId" JOIN public.projects p ON p.id=m."projectId" WHERE t.id="taskId" AND p."userId"=(SELECT auth.uid())::text) AND EXISTS (SELECT 1 FROM public.tags g WHERE g.id="tagId" AND g."userId"=(SELECT auth.uid())::text));
CREATE POLICY "task_tags_insert_own" ON public."task_tags" FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.tasks t JOIN public.milestones m ON m.id=t."milestoneId" JOIN public.projects p ON p.id=m."projectId" WHERE t.id="taskId" AND p."userId"=(SELECT auth.uid())::text) AND EXISTS (SELECT 1 FROM public.tags g WHERE g.id="tagId" AND g."userId"=(SELECT auth.uid())::text));
CREATE POLICY "task_tags_delete_own" ON public."task_tags" FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.tasks t JOIN public.milestones m ON m.id=t."milestoneId" JOIN public.projects p ON p.id=m."projectId" WHERE t.id="taskId" AND p."userId"=(SELECT auth.uid())::text) AND EXISTS (SELECT 1 FROM public.tags g WHERE g.id="tagId" AND g."userId"=(SELECT auth.uid())::text));

GRANT SELECT, INSERT, DELETE ON TABLE public."ai_recommendations" TO authenticated;
CREATE POLICY "ai_recommendations_select_own" ON public."ai_recommendations" FOR SELECT TO authenticated USING ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "ai_recommendations_insert_own" ON public."ai_recommendations" FOR INSERT TO authenticated WITH CHECK ("userId" = (SELECT auth.uid())::text);
CREATE POLICY "ai_recommendations_delete_own" ON public."ai_recommendations" FOR DELETE TO authenticated USING ("userId" = (SELECT auth.uid())::text);
