using Microsoft.Extensions.DependencyInjection;
using UniFix.Application.Abstractions;
using UniFix.Application.Analytics;
using UniFix.Application.Auth;
using UniFix.Application.Facilities;
using UniFix.Application.Lookups;
using UniFix.Application.Notifications;
using UniFix.Application.Reports;

namespace UniFix.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        services.AddSingleton<IClock, SystemClock>();

        services.AddScoped<LoginHandler>();
        services.AddScoped<RefreshHandler>();
        services.AddScoped<LogoutHandler>();
        services.AddScoped<GetMeHandler>();
        services.AddScoped<RegisterHandler>();
        services.AddScoped<ForgotPasswordHandler>();
        services.AddScoped<ResetPasswordHandler>();
        services.AddScoped<ChangePasswordHandler>();

        services.AddScoped<ListUsersHandler>();
        services.AddScoped<CreateUserHandler>();
        services.AddScoped<UpdateUserHandler>();
        services.AddScoped<DeleteUserHandler>();
        services.AddScoped<ApproveUserHandler>();
        services.AddScoped<RejectUserHandler>();
        services.AddScoped<CreateUniversityHandler>();
        services.AddScoped<ListUniversitiesHandler>();
        services.AddScoped<GetUniversitySettingsHandler>();
        services.AddScoped<UpdateUniversitySettingsHandler>();

        services.AddScoped<ResolveFacilityHandler>();
        services.AddScoped<GenerateQrHandler>();
        services.AddScoped<RevokeQrHandler>();
        services.AddScoped<GetQrLabelHandler>();
        services.AddScoped<CreateBuildingHandler>();
        services.AddScoped<UpdateBuildingHandler>();
        services.AddScoped<CreateLocationHandler>();
        services.AddScoped<UpdateLocationHandler>();
        services.AddScoped<GetQrMetadataHandler>();
        services.AddScoped<ListBuildingsHandler>();
        services.AddScoped<ListLocationsHandler>();
        services.AddScoped<GetLocationHandler>();
        services.AddScoped<ListCategoriesHandler>();
        services.AddScoped<ManageCategoriesHandler>();
        services.AddScoped<CreateCategoryHandler>();
        services.AddScoped<UpdateCategoryHandler>();
        services.AddScoped<SetCategoryDefaultDepartmentHandler>();

        services.AddScoped<SubmitReportHandler>();
        services.AddScoped<GetReportsHandler>();
        services.AddScoped<GetVerificationQueueHandler>();
        services.AddScoped<GetMyAssignmentsHandler>();
        services.AddScoped<GetReportHandler>();
        services.AddScoped<UploadReportImageHandler>();
        services.AddScoped<GetMediaHandler>();
        services.AddScoped<GetSignedMediaHandler>();
        services.AddScoped<GetDuplicateHintHandler>();
        services.AddScoped<MarkDuplicateReportHandler>();
        services.AddScoped<AssignReportHandler>();
        services.AddScoped<CreateWorkUpdateHandler>();
        services.AddScoped<LogWorkTimeHandler>();
        services.AddScoped<GetWorkUpdatesHandler>();
        services.AddScoped<ChangeReportStatusHandler>();
        services.AddScoped<VerificationDecisionHandler>();
        services.AddScoped<SetReportPriorityHandler>();
        services.AddScoped<WithdrawReportHandler>();
        services.AddScoped<SubmitFeedbackHandler>();
        services.AddScoped<ListDepartmentsHandler>();
        services.AddScoped<CreateDepartmentHandler>();
        services.AddScoped<UpdateDepartmentHandler>();

        services.AddScoped<GetOverviewHandler>();
        services.AddScoped<GetDetailedAnalyticsHandler>();
        services.AddScoped<ExportAnalyticsCsvHandler>();

        services.AddScoped<GetNotificationsHandler>();
        services.AddScoped<GetUnreadCountHandler>();
        services.AddScoped<MarkNotificationReadHandler>();
        services.AddScoped<MarkAllNotificationsReadHandler>();

        return services;
    }
}
