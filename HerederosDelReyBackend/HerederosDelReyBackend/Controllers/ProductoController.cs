using HerederosDelReyBackend.DTOs;
using HerederosDelReyBackend.Exceptions;
using HerederosDelReyBackend.Interfaces;
using HerederosDelReyBackend.Security;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace HerederosDelReyBackend.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class ProductoController : ControllerBase
    {
        private readonly IProductoService _service;
        public ProductoController(IProductoService service)
        {
            _service = service;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll()
        => Ok(await _service.GetAllAsync());

        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetById(int id)
        {
            var producto = await _service.GetByIdAsync(id);

            if (producto == null)
                return NotFound(new { mensaje = "producto no encontrado" });

            return Ok(producto);
        }

        [HttpPost]
        public async Task<IActionResult> Create(ProductoCreateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var (creado, conflicto) = await Duplicados.IntentarAsync(() => _service.AddAsync(dto));
            if (conflicto != null) return conflicto;

            return CreatedAtAction(nameof(GetById), new { id = creado.Id }, creado);
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> Update(int id, ProductoUpdateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var (ok, conflicto) = await Duplicados.IntentarAsync(() => _service.UpdateAsync(id, dto));
            if (conflicto != null) return conflicto;

            if (!ok)
                return NotFound(new { mensaje = "producto no encontrado" });

            return NoContent();
        }
        [HttpDelete("{id:int}")]
        public async Task<IActionResult> Delete(int id)
        {
            var ok = await _service.DeleteAsync(id);

            if (!ok)
                return NotFound(new { mensaje = "producto no encontrado" });

            return NoContent();
        }

        [HttpGet("Paginacion")]
        public async Task<IActionResult> GetAllPag([FromQuery] PostQueryFilter filter)
        {
            var response = await _service.GetAllAsync(filter);
            return Ok(response);
        }

        [Authorize]
        [HttpGet("Sucursal/{idSucursal:int}/Paginacion")]
        public async Task<IActionResult> GetBySucursal(
            int idSucursal,
            [FromQuery] PostQueryFilter filter)
        {
            // El vendedor solo puede consultar el inventario de su sucursal.
            if (!User.EsAdministrador())
                idSucursal = User.IdSucursalToken() ?? 0;

            if (idSucursal <= 0)
                return BadRequest(new { mensaje = "Sucursal inválida" });

            var response = await _service.GetBySucursalAsync(
                filter,
                idSucursal
            );

            return Ok(response);
        }

    }
}
