
using HerederosDelReyBackend.Data;
using HerederosDelReyBackend.DTOs;
using HerederosDelReyBackend.Interfaces;
using HerederosDelReyBackend.Models;
using Microsoft.EntityFrameworkCore;

namespace HerederosDelReyBackend.Repositories
{
    public class ProductoRepository : GenericRepository<Producto>, IProductoRepository
    {
        public ProductoRepository(HerederosDelReyContext context) : base(context)
        {
        }

        // LISTADO GENERAL DE PRODUCTOS
        public async Task<PagedList<Producto>> GetAllAsync(PostQueryFilter filter)
        {
            var query = GetAllAsQueryable()
                .Include(x => x.IdMarcaNavigation)
                .Include(x => x.IdCategoriaNavigation)
                .Include(x => x.Lotes)
                .AsQueryable();

            if (!string.IsNullOrWhiteSpace(filter.Buscar))
            {
                var buscar = filter.Buscar.Trim().ToLower();

                query = query.Where(x =>
                    x.Nombre.ToLower().Contains(buscar)
                    || x.IdCategoriaNavigation.Nombre.ToLower().Contains(buscar)
                );
            }

            return await PagedList<Producto>.CreateAsync(
                query,
                filter.PageNumber,
                filter.PageSize
            );
        }

        // LISTADO DE PRODUCTOS DISPONIBLES POR SUCURSAL
        public async Task<PagedList<Producto>> GetBySucursalAsync(
            PostQueryFilter filter,
            int idSucursal)
        {
            // Cargar únicamente los lotes activos
            // pertenecientes a la sucursal solicitada.
            var query = GetAllAsQueryable()
                .Include(x => x.IdMarcaNavigation)
                .Include(x => x.IdCategoriaNavigation)
                .Include(x => x.Lotes.Where(l =>
                    !l.Estado &&
                    l.IdSucursal == idSucursal &&
                    l.CantidadDisponible > 0
                ))
                .AsQueryable();

            if (filter.SoloStockBajo)
            {
                // Productos con stock mínimo definido en esta sucursal cuyo stock
                // (suma de lotes activos) está en el mínimo o por debajo.
                // Incluye los agotados, que no tienen lotes con saldo.
                query = query.Where(x => x.InventarioSucursals.Any(i =>
                    !i.Estado &&
                    i.IdSucursal == idSucursal &&
                    i.StockMinimo > 0 &&
                    (x.Lotes
                        .Where(l => !l.Estado && l.IdSucursal == idSucursal && l.CantidadDisponible > 0)
                        .Sum(l => (decimal?)l.CantidadDisponible) ?? 0) <= i.StockMinimo
                ));
            }
            else
            {
                query = query.Where(x => x.Lotes.Any(l =>
                    !l.Estado &&
                    l.IdSucursal == idSucursal &&
                    l.CantidadDisponible > 0
                ));
            }

            // Búsqueda de productos
            if (!string.IsNullOrWhiteSpace(filter.Buscar))
            {
                var buscar = filter.Buscar.Trim().ToLower();

                query = query.Where(x =>
                    x.Nombre.ToLower().Contains(buscar)
                    || x.IdCategoriaNavigation.Nombre.ToLower().Contains(buscar)
                );
            }

            return await PagedList<Producto>.CreateAsync(
                query,
                filter.PageNumber,
                filter.PageSize
            );
        }
    }
}
