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
    private readonly ListDepartmentsHandler _departments;
    private readonly CreateBuildingHandler _createBuilding;
    private readonly UpdateBuildingHandler _updateBuilding;
    private readonly CreateLocationHandler _createLocation;
    private readonly UpdateLocationHandler _updateLocation;

    public LookupsController(
        ListBuildingsHandler buildings,
        ListLocationsHandler locations,
        GetLocationHandler getLocation,
        ListCategoriesHandler categories,
        ListDepartmentsHandler departments,
        CreateBuildingHandler createBuilding,
        UpdateBuildingHandler updateBuilding,
        CreateLocationHandler createLocation,
        UpdateLocationHandler updateLocation)
    {
        _buildings = buildings;
        _locations = locations;
        _getLocation = getLocation;
        _categories = categories;
        _departments = departments;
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

    [HttpGet("departments")]
    public Task<IReadOnlyList<DepartmentDto>> Departments(CancellationToken ct) =>
        _departments.HandleAsync(ct);
}
