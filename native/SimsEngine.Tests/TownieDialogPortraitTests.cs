using System.Buffers.Binary;
using System.Text.Json;
using SimsEngine.Content;
using SimsEngine.Formats;
using SimsEngine.Simulation;
using SimsSimulation;
using Xunit;

namespace SimsEngine.Tests;

public sealed class TownieDialogPortraitTests
{
    [InstalledFact]
    public void TowniesWithoutAStoredPortraitShowTheirOwnFace()
    {
        var gameDir = TestGameLocator.Locate()!;
        var house = Path.Combine(gameDir, "UserData", "Houses", "House05.iff");
        TestGameLocator.RequireFile(house);
        var output = Path.Combine(Path.GetTempPath(), $"sims-townie-portrait-{Guid.NewGuid():N}");
        Directory.CreateDirectory(output);
        try
        {
            var boot = WorldBootstrap.Load(gameDir, house);
            var geometry = AvatarSceneGeometry.For(gameDir, boot.Registry);
            IReadOnlyList<AvatarSceneGeometry.PosedHeadMesh>? Meshes(ObjectEntry entry) =>
                SimPortrait.HeadMeshes(entry, boot.World, 1, geometry)?.Meshes;
            var images = new PanelImages(output, boot.Registry) { HeadMeshes = Meshes };
            var placeholders = new PanelImages(output, boot.Registry);
            var caller = Assert.IsType<XPerson>(boot.World.ObjectById(18));
            var guid = 0x7A110000u;
            var townies = boot.Registry.Entries.Where(entry => entry.Scan == ObjectScan.NpcDate).ToArray().Select((template, index) =>
            {
                var objd = template.Chunk.Data.ToArray();
                BinaryPrimitives.WriteUInt16LittleEndian(objd.AsSpan(2 * (int)ObjdField.Type), (ushort)XPerson.PersonType);
                BinaryPrimitives.WriteUInt32LittleEndian(objd.AsSpan(0x1c), ++guid);
                var file = template.File.WithChunkDataResized(ResourceType.Objd, template.Chunk.Id, objd);
                boot.Registry.RegisterFile(file, $"User{90000 + index}.iff", ObjectScan.People);
                return boot.Registry.Find(guid)!;
            }).ToArray();
            Assert.NotEmpty(townies);

            string? FileOf(object? image) => image is null ? null : JsonSerializer.SerializeToElement(image).GetProperty("file").GetString();
            byte[] Pixels(string file) => BitmapCodec.Read(File.ReadAllBytes(Path.Combine(output, file))).Rgba;
            SimulationDialogRecord Dialog(string spec) => new("townie", caller, null, 1, "", "", null, null, null)
            {
                ImageFile = new IffFile(boot.Registry.Entries[0].File.Bytes, spec),
                ImageBitmapId = 1,
            };

            foreach (var townie in townies)
            {
                var spec = $"dialog-neighbor:{townie.Guid:X8}:";
                var shown = FileOf(images.DialogImage(Dialog(spec)));
                Assert.NotNull(shown);
                Assert.NotEqual(FileOf(placeholders.DialogImage(Dialog(spec))), shown);

                var face = BitmapCodec.Read(SimPortrait.FaceBitmap(Meshes(townie)!));
                var dialog = Pixels(shown);
                for (var y = 0; y < face.Height; y++)
                    Assert.True(face.Rgba.AsSpan(y * face.Width * 4, face.Width * 4)
                        .SequenceEqual(dialog.AsSpan(((y + 2) * 45 + 5) * 4, face.Width * 4)), $"{townie.Source} row {y}");

                Assert.NotNull(images.Portrait(townie.Guid));
                Assert.NotNull(images.NeighborPortrait(townie.Guid));
                Assert.NotNull(images.DialogImage(Dialog($"dialog-spec:rel 0x{townie.Guid:X8}")));
            }
        }
        finally
        {
            Directory.Delete(output, recursive: true);
        }
    }
}
