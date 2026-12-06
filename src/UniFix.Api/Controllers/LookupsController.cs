using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Facilities;
using UniFix.Application.Lookups;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1")]
[Authorize]
public sealed class LookupsController : ControllerBase
{
    private readonly ListBuildingsHandler _buildings;
    private readonly ListLocationsHandler _locations;
    private readonly GetLocationHandler _getLocation;
    private readonly ListCategoriesHandler _categories;
    private readonly ManageCategoriesHandler _manageCategories;
    private readonly CreateCategoryHandler _createCategory;
    private readonly UpdateCategoryHandler _updateCategory;
    private readonly SetCategoryDefaultDepartmentHandler _setCategoryDefaultDepartment;
    private readonly ListDepartmentsHandler _departments;
    private readonly CreateDepartmentHandler _createDepartment;
    private readonly UpdateDepartmentHandler _updateDepartment;
    private readonly CreateBuildingHandler _createBuilding;
    private readonly UpdateBuildingHandler _updateBuilding;
    private readonly CreateLocationHandler _createLocation;
    private readonly UpdateLocationHandler _updateLocation;

    public LookupsController(
        ListBuildingsHandler buildings,
        ListLocationsHandler locations,
        GetLocationHandler getLocation,
        ListCategoriesHandler categories,
        ManageCategoriesHandler manageCategories,
        CreateCategoryHandler createCategory,
        UpdateCategoryHandler updateCategory,
        SetCategoryDefaultDepartmentHandler setCategoryDefaultDepartment,
        ListDepartmentsHandler departments,
        CreateDepartmentHandler createDepartment,
        UpdateDepartmentHandler updateDepartment,
        CreateBuildingHandler createBuilding,
        UpdateBuildingHandler updateBuilding,
        CreateLocationHandler createLocation,
        UpdateLocationHandler updateLocation)
    {
        _buildings = buildings;
        _locations = locations;
        _getLocation = getLocation;
        _categories = categories;
        _manageCategories = manageCategories;
        _createCategory = createCategory;
        _updateCategory = updateCategory;
        _setCategoryDefaultDepartment = setCategoryDefaultDepartment;
        _departments = departments;
        _createDepartment = createDepartment;
        _updateDepartment = updateDepartment;
        _createBuilding = createBuilding;
        _updateBuilding = updateBuilding;
        _createLocation = createLocation;
        _updateLocation = updateLocation;
    }

    [HttpGet("buildings")]
    public Task<IReadOnlyList<BuildingDto>> Buildings(
        [FromQuery] bool includeInactive,
        CancellationToken ct) =>
        _buildings.HandleAsync(includeInactive, ct);

    [HttpPost("buildings")]
    public Task<BuildingDto> CreateBuilding(
        [FromBody] CreateBuildingRequest request,
        CancellationToken ct) =>
        _createBuilding.HandleAsync(request, ct);

    [HttpPatch("buildings/{id:guid}")]
    public Task<BuildingDto> UpdateBuilding(
        Guid id,
        [FromBody] UpdateBuildingRequest request,
        CancellationToken ct) =>
        _updateBuilding.HandleAsync(id, request, ct);

    [HttpGet("locations")]
    public Task<IReadOnlyList<LocationDto>> Locations(
        [FromQuery] Guid? buildingId,
        [FromQuery] string? q,
        [FromQuery] bool includeInactive,
        CancellationToken ct) =>
        _locations.HandleAsync(buildingId, q, includeInactive, ct);

    [HttpGet("locations/{id:guid}")]
    public Task<LocationDto?> GetLocation(Guid id, CancellationToken ct) =>
        _getLocation.HandleAsync(id, ct);

    [HttpPost("locations")]
    public Task<LocationDto> CreateLocation(
        [FromBody] CreateLocationRequest request,
        CancellationToken ct) =>
        _createLocation.HandleAsync(request, ct);

    [HttpPatch("locations/{id:guid}")]
    public Task<LocationDto> UpdateLocation(
        Guid id,
        [FromBody] UpdateLocationRequest request,
        CancellationToken ct) =>
        _updateLocation.HandleAsync(id, request, ct);

    [HttpGet("categories")]
    public Task<IReadOnlyList<CategoryRefDto>> Categories(CancellationToken ct) =>
        _categories.HandleAsync(ct);

    [HttpGet("categories/manage")]
    public Task<IReadOnlyList<CategorySettingDto>> ManageCategories(
        [FromQuery] bool includeInactive, CancellationToken ct) =>
        _manageCategories.HandleAsync(includeInactive, ct);

    [HttpPost("categories")]
    public Task<CategorySettingDto> CreateCategory(
        [FromBody] CreateCategoryRequest request, CancellationToken ct) =>
        _createCategory.HandleAsync(request, ct);

    [HttpPatch("categories/{id:guid}")]
    public Task<CategorySettingDto> UpdateCategory(
        Guid id, [FromBody] UpdateCategoryRequest request, CancellationToken ct) =>
        _updateCategory.HandleAsync(id, request, ct);

    [HttpPut("categories/{id:guid}/default-department")]
    public Task<CategorySettingDto> SetCategoryDefaultDepartment(
        Guid id, [FromBody] SetCategoryDefaultDepartmentRequest request, CancellationToken ct) =>
        _setCategoryDefaultDepartment.HandleAsync(id, request, ct);

    [HttpGet("departments")]
    public Task<IReadOnlyList<DepartmentDto>> Departments(
        [FromQuery] bool includeInactive, CancellationToken ct) =>
        _departments.HandleAsync(includeInactive, ct);

    [HttpPost("departments")]
    public Task<DepartmentDto> CreateDepartment(
        [FromBody] CreateDepartmentRequest request, CancellationToken ct) =>
        _createDepartment.HandleAsync(request, ct);

    [HttpPatch("departments/{id:guid}")]
    public Task<DepartmentDto> UpdateDepartment(
        Guid id, [FromBody] UpdateDepartmentRequest request, CancellationToken ct) =>
        _updateDepartment.HandleAsync(id, request, ct);
}
