<!--
  Copyright (C) 2022 Nethesis S.r.l.
  SPDX-License-Identifier: GPL-3.0-or-later
-->
<template>
  <cv-grid fullWidth>
    <cv-row>
      <cv-column class="page-title">
        <h2>{{ $t("settings.title") }}</h2>
      </cv-column>
    </cv-row>
    <cv-row v-if="error.getConfiguration">
      <cv-column>
        <NsInlineNotification
          kind="error"
          :title="$t('action.get-configuration')"
          :description="error.getConfiguration"
          :showCloseButton="false"
        />
      </cv-column>
    </cv-row>
    <cv-row>
      <cv-column>
        <cv-tile light>
          <cv-form @submit.prevent="configureModule">
            <cv-text-input
              :label="$t('settings.coolify_fqdn')"
              placeholder="coolify.example.org"
              v-model.trim="host"
              class="mg-bottom"
              :invalid-message="$t(error.host)"
              :disabled="loading.getConfiguration || loading.configureModule"
              ref="host"
            >
            </cv-text-input>
            <cv-toggle
              value="letsEncrypt"
              :label="$t('settings.lets_encrypt')"
              v-model="isLetsEncryptEnabled"
              :disabled="loading.getConfiguration || loading.configureModule"
              class="mg-bottom"
            >
              <template slot="text-left">{{
                $t("settings.disabled")
              }}</template>
              <template slot="text-right">{{
                $t("settings.enabled")
              }}</template>
            </cv-toggle>
            <cv-toggle
              value="httpToHttps"
              :label="$t('settings.http_to_https')"
              v-model="isHttpToHttpsEnabled"
              :disabled="loading.getConfiguration || loading.configureModule"
              class="mg-bottom"
            >
              <template slot="text-left">{{
                $t("settings.disabled")
              }}</template>
              <template slot="text-right">{{
                $t("settings.enabled")
              }}</template>
            </cv-toggle>
              <!-- advanced options -->
            <cv-accordion ref="accordion" class="maxwidth mg-bottom">
              <cv-accordion-item :open="toggleAccordion[0]">
                <template slot="title">{{ $t("settings.advanced") }}</template>
                <template slot="content">
                  <cv-dropdown
                    v-model="sshHostKeyChecking"
                    :label="$t('settings.ssh_host_key_checking')"
                    :helper-text="$t('settings.ssh_host_key_checking_helper')"
                    :invalid-message="error.ssh_host_key_checking"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                    ref="ssh_host_key_checking"
                  >
                    <cv-dropdown-item value="warn">{{
                      $t("settings.ssh_host_key_checking_warn")
                    }}</cv-dropdown-item>
                    <cv-dropdown-item value="enforce">{{
                      $t("settings.ssh_host_key_checking_enforce")
                    }}</cv-dropdown-item>
                    <cv-dropdown-item value="off">{{
                      $t("settings.ssh_host_key_checking_off")
                    }}</cv-dropdown-item>
                  </cv-dropdown>
                  <cv-dropdown
                    v-model="resourceProfile"
                    :label="$t('settings.resource_profile')"
                    :helper-text="$t('settings.resource_profile_helper')"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                  >
                    <cv-dropdown-item value="light">{{
                      $t("settings.resource_profile_light")
                    }}</cv-dropdown-item>
                    <cv-dropdown-item value="standard">{{
                      $t("settings.resource_profile_standard")
                    }}</cv-dropdown-item>
                    <cv-dropdown-item value="heavy">{{
                      $t("settings.resource_profile_heavy")
                    }}</cv-dropdown-item>
                  </cv-dropdown>
                  <cv-toggle
                    v-model="pruneEnabled"
                    :label="$t('settings.prune_enabled')"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                  >
                    <template slot="text-left">{{
                      $t("settings.disabled")
                    }}</template>
                    <template slot="text-right">{{
                      $t("settings.enabled")
                    }}</template>
                  </cv-toggle>
                  <cv-text-input
                    v-model="pruneRetentionDays"
                    :label="$t('settings.prune_retention_days')"
                    :helper-text="$t('settings.prune_retention_days_helper')"
                    :invalid-message="error.prune_retention_days"
                    :disabled="loading.getConfiguration || loading.configureModule || !pruneEnabled"
                    class="mg-bottom"
                  ></cv-text-input>
                  <cv-text-input
                    v-model="allowedIpsText"
                    :label="$t('settings.allowed_ips')"
                    :helper-text="$t('settings.allowed_ips_helper')"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                  ></cv-text-input>
                  <cv-text-input
                    v-model="additionalDomainsText"
                    :label="$t('settings.additional_domains')"
                    :helper-text="$t('settings.additional_domains_helper')"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                  ></cv-text-input>
                  <cv-toggle
                    v-model="localHostingEnabled"
                    :label="$t('settings.local_hosting')"
                    :disabled="loading.getConfiguration || loading.configureModule"
                    class="mg-bottom"
                  >
                    <template slot="text-left">{{
                      $t("settings.disabled")
                    }}</template>
                    <template slot="text-right">{{
                      $t("settings.enabled")
                    }}</template>
                  </cv-toggle>
                  <div class="oidc-help">
                    <p>{{ $t("settings.oidc_help") }}</p>
                    <ul>
                      <li>Generic OIDC: https://{{ host }}/auth/oidc/callback</li>
                      <li>Zitadel: https://{{ host }}/auth/zitadel/callback</li>
                      <li>Authentik: https://{{ host }}/auth/authentik/callback</li>
                      <li>{{ $t("settings.oidc_scopes") }}: openid email profile</li>
                    </ul>
                    <p>{{ $t("settings.oidc_help_steps") }}</p>
                  </div>
                </template>
              </cv-accordion-item>
            </cv-accordion>
            <cv-row v-if="error.configureModule">
              <cv-column>
                <NsInlineNotification
                  kind="error"
                  :title="$t('action.configure-module')"
                  :description="error.configureModule"
                  :showCloseButton="false"
                />
              </cv-column>
            </cv-row>
            <NsButton
              kind="primary"
              :icon="Save20"
              :loading="loading.configureModule"
              :disabled="loading.getConfiguration || loading.configureModule"
              >{{ $t("settings.save") }}</NsButton
            >
            <NsButton
              kind="secondary"
              class="mg-left"
              :loading="loading.restartApp"
              :disabled="loading.getConfiguration || loading.restartApp"
              @click="restartApp"
              >{{ $t("settings.restart_coolify") }}</NsButton
            >
            <NsInlineNotification
              v-if="error.restartApp"
              kind="error"
              :title="$t('settings.restart_coolify')"
              :description="error.restartApp"
              :showCloseButton="false"
            />
          </cv-form>
        </cv-tile>
      </cv-column>
    </cv-row>
  </cv-grid>
</template>

<script>
import to from "await-to-js";
import { mapState } from "vuex";
import {
  QueryParamService,
  UtilService,
  TaskService,
  IconService,
  PageTitleService,
} from "@nethserver/ns8-ui-lib";

export default {
  name: "Settings",
  mixins: [
    TaskService,
    IconService,
    UtilService,
    QueryParamService,
    PageTitleService,
  ],
  pageTitle() {
    return this.$t("settings.title") + " - " + this.appName;
  },
  data() {
    return {
      q: {
        page: "settings",
      },
      urlCheckInterval: null,
      host: "",
      isLetsEncryptEnabled: false,
      isHttpToHttpsEnabled: true,
      sshHostKeyChecking: "warn",
      resourceProfile: "standard",
      pruneEnabled: true,
      pruneRetentionDays: "7",
      allowedIpsText: "",
      localHostingEnabled: false,
      additionalDomainsText: "",
      loading: {
        getConfiguration: false,
        configureModule: false,
        restartApp: false,
      },
      error: {
        getConfiguration: "",
        configureModule: "",
        restartApp: "",
        host: "",
        lets_encrypt: "",
        http2https: "",
        ssh_host_key_checking: "",
        prune_retention_days: "",
      },
    };
  },
  computed: {
    ...mapState(["instanceName", "core", "appName"]),
  },
  created() {
    this.getConfiguration();
  },
  beforeRouteEnter(to, from, next) {
    next((vm) => {
      vm.watchQueryData(vm);
      vm.urlCheckInterval = vm.initUrlBindingForApp(vm, vm.q.page);
    });
  },
  beforeRouteLeave(to, from, next) {
    clearInterval(this.urlCheckInterval);
    next();
  },
  methods: {
    async getConfiguration() {
      this.loading.getConfiguration = true;
      this.error.getConfiguration = "";
      const taskAction = "get-configuration";
      const eventId = this.getUuid();

      // register to task error
      this.core.$root.$once(
        `${taskAction}-aborted-${eventId}`,
        this.getConfigurationAborted
      );

      // register to task completion
      this.core.$root.$once(
        `${taskAction}-completed-${eventId}`,
        this.getConfigurationCompleted
      );

      const res = await to(
        this.createModuleTaskForApp(this.instanceName, {
          action: taskAction,
          extra: {
            title: this.$t("action." + taskAction),
            isNotificationHidden: true,
            eventId,
          },
        })
      );
      const err = res[0];

      if (err) {
        console.error(`error creating task ${taskAction}`, err);
        this.error.getConfiguration = this.getErrorMessage(err);
        this.loading.getConfiguration = false;
        return;
      }
    },
    getConfigurationAborted(taskResult, taskContext) {
      console.error(`${taskContext.action} aborted`, taskResult);
      this.error.getConfiguration = this.$t("error.generic_error");
      this.loading.getConfiguration = false;
    },
    getConfigurationCompleted(taskContext, taskResult) {
      const config = taskResult.output;
      this.host = config.host;
      this.isLetsEncryptEnabled = config.lets_encrypt;
      this.isHttpToHttpsEnabled = config.http2https;
      this.sshHostKeyChecking = config.ssh_host_key_checking || "warn";
      this.resourceProfile = config.resource_profile || "standard";
      this.pruneEnabled = config.prune_enabled !== false;
      this.pruneRetentionDays = String(config.prune_retention_days || 7);
      this.allowedIpsText = (config.allowed_ips || []).join(", ");
      this.localHostingEnabled = !!config.enable_local_hosting;
      this.additionalDomainsText = (config.additional_domains || []).join(", ");

      this.loading.getConfiguration = false;
      this.focusElement("host");
    },
    validateConfigureModule() {
      this.clearErrors(this);

      let isValidationOk = true;
      if (!this.host) {
        this.error.host = "common.required";

        if (isValidationOk) {
          this.focusElement("host");
        }
        isValidationOk = false;
      }
      const retention = Number(this.pruneRetentionDays);
      if (
        this.pruneEnabled &&
        (!Number.isInteger(retention) || retention < 1 || retention > 365)
      ) {
        this.error.prune_retention_days = this.$t(
          "settings.prune_retention_days_invalid"
        );
        isValidationOk = false;
      }
      return isValidationOk;
    },
    configureModuleValidationFailed(validationErrors) {
      this.loading.configureModule = false;
      let focusAlreadySet = false;

      for (const validationError of validationErrors) {
        const param = validationError.parameter;
        // set i18n error message
        this.error[param] = this.$t("settings." + validationError.error);

        if (!focusAlreadySet) {
          this.focusElement(param);
          focusAlreadySet = true;
        }
      }
    },
    async configureModule() {
      this.error.test_imap = false;
      this.error.test_smtp = false;
      const isValidationOk = this.validateConfigureModule();
      if (!isValidationOk) {
        return;
      }

      this.loading.configureModule = true;
      const taskAction = "configure-module";
      const eventId = this.getUuid();

      // register to task error
      this.core.$root.$once(
        `${taskAction}-aborted-${eventId}`,
        this.configureModuleAborted
      );

      // register to task validation
      this.core.$root.$once(
        `${taskAction}-validation-failed-${eventId}`,
        this.configureModuleValidationFailed
      );

      // register to task completion
      this.core.$root.$once(
        `${taskAction}-completed-${eventId}`,
        this.configureModuleCompleted
      );
      const res = await to(
        this.createModuleTaskForApp(this.instanceName, {
          action: taskAction,
          data: {
            host: this.host,
            lets_encrypt: this.isLetsEncryptEnabled,
            http2https: this.isHttpToHttpsEnabled,
            ssh_host_key_checking: this.sshHostKeyChecking,
            resource_profile: this.resourceProfile,
            prune_enabled: this.pruneEnabled,
            prune_retention_days: Number(this.pruneRetentionDays),
            enable_local_hosting: this.localHostingEnabled,
            additional_domains: this.additionalDomainsText
              .split(",")
              .map((d) => d.trim())
              .filter(Boolean),
            allowed_ips: this.allowedIpsText
              .split(",")
              .map((ip) => ip.trim())
              .filter(Boolean),
          },
          extra: {
            title: this.$t("settings.instance_configuration", {
              instance: this.instanceName,
            }),
            description: this.$t("settings.configuring"),
            eventId,
          },
        })
      );
      const err = res[0];

      if (err) {
        console.error(`error creating task ${taskAction}`, err);
        this.error.configureModule = this.getErrorMessage(err);
        this.loading.configureModule = false;
        return;
      }
    },
    configureModuleAborted(taskResult, taskContext) {
      console.error(`${taskContext.action} aborted`, taskResult);
      this.error.configureModule = this.$t("error.generic_error");
      this.loading.configureModule = false;
    },
    configureModuleCompleted() {
      this.loading.configureModule = false;

      // reload configuration
      this.getConfiguration();
    },
    async restartApp() {
      this.error.restartApp = "";
      this.loading.restartApp = true;
      const taskAction = "restart-app";
      const eventId = this.getUuid();

      // register to task error
      this.core.$root.$once(
        `${taskAction}-aborted-${eventId}`,
        this.restartAppAborted
      );

      // register to task completion
      this.core.$root.$once(
        `${taskAction}-completed-${eventId}`,
        this.restartAppCompleted
      );

      const res = await to(
        this.createModuleTaskForApp(this.instanceName, {
          action: taskAction,
          extra: {
            title: this.$t("settings.restart_coolify"),
            isNotificationHidden: true,
            eventId,
          },
        })
      );
      const err = res[0];

      if (err) {
        console.error(`error creating task ${taskAction}`, err);
        this.error.restartApp = this.getErrorMessage(err);
        this.loading.restartApp = false;
        return;
      }
    },
    restartAppAborted(taskResult, taskContext) {
      console.error(`${taskContext.action} aborted`, taskResult);
      this.error.restartApp = this.$t("error.generic_error");
      this.loading.restartApp = false;
    },
    restartAppCompleted() {
      this.loading.restartApp = false;
    },
  },
};
</script>

<style scoped lang="scss">
@import "../styles/carbon-utils";
.mg-bottom {
  margin-bottom: $spacing-06;
}

.mg-left {
  margin-left: $spacing-03;
}

.maxwidth {
  max-width: 38rem;
}
</style>