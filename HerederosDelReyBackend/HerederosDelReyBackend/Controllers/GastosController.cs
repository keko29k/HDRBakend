using HerederosDelReyBackend.DTOs;
using HerederosDelReyBackend.DTOs.DTO_CREATE;
using HerederosDelReyBackend.Interfaces;
using HerederosDelReyBackend.Security;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace HerederosDelReyBackend.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class GastosController : ControllerBase
    {
        private readonly IGastosService _service;
        public GastosController(IGastosService service)
        {
            _service = service;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll()
        => Ok(await _service.GetAllAsync());

        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetById(int id)
        {
            var gasto = await _service.GetByIdAsync(id);

            if (gasto == null)
                return NotFound(new { mensaje = "gasto no encontrado" });

            return Ok(gasto);
        }

        [HttpPost]
        public async Task<IActionResult> Create(GastosCreateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var creado = await _service.AddAsync(dto);

            return CreatedAtAction(nameof(GetById), new { id = creado.Id }, creado);
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> Update(int id, GastosUpdateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var ok = await _service.UpdateAsync(id, dto);

            if (!ok)
                return NotFound(new { mensaje = "gasto no encontrado" });

            return NoContent();
        }
        [HttpDelete("{id:int}")]
        public async Task<IActionResult> Delete(int id)
        {
            var ok = await _service.DeleteAsync(id);

            if (!ok)
                return NotFound(new { mensaje = "gasto no encontrado" });

            return NoContent();
        }

        [Authorize]
        [HttpGet("Paginacion")]
        public async Task<IActionResult> GetAllPag([FromQuery] PostQueryFilter filter)
        {
            // Vendedor: solo su sucursal. Administrador: la que elija (o todas).
            filter.IdSucursal = User.SucursalVisible(filter.IdSucursal);

            var response = await _service.GetAllAsync(filter);
            return Ok(response);
        }

    }
}
