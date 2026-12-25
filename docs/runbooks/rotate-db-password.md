# Runbook: rotate the Fuchka Express database password

Use this runbook whenever the PostgreSQL password must change — for example after
the Module-15 secret leak, or as part of a routine quarterly rotation.

## What rotates

- The `db-password` secret stored in **Jenkins Credentials** (pipeline input).
- The PostgreSQL superuser password inside the running database (or the value in
  AWS Secrets Manager / SSM Parameter Store when the External Secrets Operator
  path is used).
- The Kubernetes `fuchka-database` Secret in the `fuchka-muntaseri` namespace
  (created by `terraform/kubernetes`).

> The password never lives in Git. Jenkins passes it as `TF_VAR_db_password`
> from the `db-password` credential, and Terraform marks it `sensitive`.

## Steps

1. **Generate a new password.**

   ```sh
   openssl rand -base64 32 | tr -d '/+=' | head -c 40
   ```

   Requirements: 32+ characters, URL-safe (no `/`, `+`, or `=`), because it is
   embedded in a `postgres://` connection string.

2. **Store it in Jenkins.**
   - Manage Jenkins → Credentials → System → Global credentials.
   - Update the `db-password` Secret text credential with the new value.

3. **Update the runtime secret store (when using AWS Secrets Manager/SSM).**

   ```sh
   aws secretsmanager put-secret-value \
     --secret-id fuchka/production/db-password \
     --secret-string '<new-password>'
   ```

   The External Secrets Operator in the cluster syncs the new value into the
   `fuchka-muntaseri` namespace automatically within its refresh interval.

4. **Rotate the password inside PostgreSQL.**

   ```sh
   kubectl exec -n fuchka-muntaseri statefulset/database -- \
     psql -U fuchka -d fuchka -c "ALTER USER fuchka WITH PASSWORD '<new-password>';"
   ```

5. **Redeploy so the backend picks up the new Secret.**

   ```sh
   # From Jenkins: run the main pipeline on main.
   # Manually:
   terraform -chdir=terraform/kubernetes apply \
     -var="kubeconfig_path=$KUBECONFIG" \
     -var="image_tag=<current-tag>" \
     -var="namespace=fuchka-muntaseri"
   kubectl rollout restart deployment/backend -n fuchka-muntaseri
   kubectl rollout status deployment/backend -n fuchka-muntaseri --timeout=180s
   ```

6. **Verify.**

   ```sh
   curl http://<frontend-nodeport>/health        # expect {"status":"ok","database":"ok"}
   kubectl logs -n fuchka-muntaseri -l app=backend --tail=20
   ```

   Any `password authentication failed` error means step 3 or 4 was skipped.

7. **Record the rotation.**
   - Note the date, who rotated it, and the credential IDs touched.
   - Keep at most one previous password in the vault for rollback; delete it
     after 24 hours.

## Rollback

If the deployment fails after rotation, restore the previous value in Jenkins
(and Secrets Manager), rerun step 4 with the old password, then redeploy.
