defmodule Xema.Cast.RefTest do
  use ExUnit.Case, async: true

  import Xema, only: [cast: 2, validate: 2]

  alias Test.FileLoader
  alias Test.RemoteLoaderExon
  alias Xema.{CastError, ValidationError}

  describe "cast/2 with a ref to the root" do
    setup do
      %{
        schema:
          Xema.new({
            :map,
            keys: :atoms,
            properties: %{
              num: {:integer, minimum: 1},
              children: {:list, items: {:ref, "#"}}
            }
          })
      }
    end

    test "returns data that needs no cast", %{schema: schema} do
      data = %{num: 1, children: [%{num: 2, children: []}, %{num: 3}]}
      assert validate(schema, data) == :ok
      assert cast(schema, data) == {:ok, data}
    end

    test "casts nested data", %{schema: schema} do
      data = %{"num" => "1", "children" => [%{"num" => "2", "children" => [%{"num" => "3"}]}]}

      assert cast(schema, data) ==
               {:ok, %{num: 1, children: [%{num: 2, children: [%{num: 3}]}]}}
    end

    test "returns a cast error with the path to the nested value", %{schema: schema} do
      assert {:error, %CastError{path: [:children, 0, :num], to: :integer, value: "x"}} =
               cast(schema, %{num: "1", children: [%{num: "x"}]})
    end

    test "returns a validation error for nested data", %{schema: schema} do
      assert cast(schema, %{num: "1", children: [%{num: "0"}]}) ==
               {:error,
                %ValidationError{
                  reason: %{
                    properties: %{
                      children: %{items: %{0 => %{properties: %{num: %{minimum: 1, value: 0}}}}}
                    }
                  }
                }}
    end
  end

  describe "cast/2 with a circular ref to a definition" do
    setup do
      %{
        schema:
          Xema.new({
            :map,
            properties: %{node: {:ref, "#/definitions/node"}},
            definitions: %{
              node:
                {:map,
                 properties: %{
                   num: {:integer, minimum: 1},
                   next: [any_of: [nil, {:ref, "#/definitions/node"}]]
                 }}
            }
          })
      }
    end

    test "casts nested data", %{schema: schema} do
      assert cast(schema, %{node: %{num: "1", next: %{num: "2", next: nil}}}) ==
               {:ok, %{node: %{num: 1, next: %{num: 2, next: nil}}}}
    end

    test "returns an error with the type of the referenced schema", %{schema: schema} do
      assert {:error, %CastError{path: [:node, :next], to: to}} =
               cast(schema, %{node: %{num: "1", next: %{num: "0"}}})

      assert [%{to: nil}, %{to: :map, reason: %ValidationError{}}] = to
    end
  end

  describe "cast/2 with a ref that leads back to the same value" do
    test "uses another any_of schema" do
      schema = Xema.new(any_of: [:integer, {:ref, "#"}])

      assert cast(schema, 1) == {:ok, 1}
      assert cast(schema, "1") == {:ok, 1}
      assert {:error, %CastError{value: "x"} = error} = cast(schema, "x")
      assert Exception.message(error) =~ "cannot cast"
    end

    test "still casts nested data" do
      schema = Xema.new(any_of: [:integer, {:list, items: {:ref, "#"}}, {:ref, "#"}])

      assert cast(schema, ["1", ["2", ["3"]]]) == {:ok, [1, [2, [3]]]}
    end

    test "returns an error for refs that only refer to each other" do
      schema =
        Xema.new(
          {:map,
           properties: %{a: {:ref, "#/definitions/x"}},
           definitions: %{x: {:ref, "#/definitions/y"}, y: {:ref, "#/definitions/x"}}}
        )

      assert {:error, %CastError{path: [:a]}} = cast(schema, %{a: 1})
    end
  end

  test "cast/2 with a not inlined ref" do
    schema =
      Xema.new(
        {:map, properties: %{num: {:ref, "#/definitions/int"}}, definitions: %{int: :integer}},
        inline: false
      )

    assert cast(schema, %{num: "1"}) == {:ok, %{num: 1}}
  end

  test "cast/2 with a root ref in a remote schema" do
    schema =
      Xema.new(
        {:map,
         id: "http://localhost:1234",
         properties: %{name: {:ref, "xema_name.exon#/definitions/or_nil"}}},
        loader: RemoteLoaderExon
      )

    assert cast(schema, %{name: 5}) == {:ok, %{name: "5"}}
    assert cast(schema, %{name: nil}) == {:ok, %{name: nil}}
  end

  test "cast/2 with a circular remote ref" do
    schema = Xema.new({:ref, "http://localhost:1234/circular.exon"}, loader: FileLoader)

    assert cast(schema, %{bar: "1", foo: %{bar: "2", foo: %{bar: "3"}}}) ==
             {:ok, %{bar: 1, foo: %{bar: 2, foo: %{bar: 3}}}}
  end
end
